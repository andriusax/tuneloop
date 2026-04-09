require "net/http"
require "json"

# Wraps the LALAL.AI API stem separation flow in three steps:
#   1. upload(preview_url) — upload the 30s audio preview, returns a source_id
#   2. submit(source_id)   — queue the stem job, returns a task_id
#   3. poll(task_id)       — check if done, returns { vocal_url:, instrumental_url: } or nil
class StemService
  BASE_URL = "https://www.lalal.ai"

  # Downloads audio from preview_url and uploads it to LALAL.AI.
  # Returns the source_id on success, nil on failure.
  def self.upload(preview_url)
    audio_data = fetch_audio(preview_url)
    return nil if audio_data.nil?

    filename = preview_url.to_s.include?(".m4a") ? "preview.m4a" : "preview.mp3"

    uri = URI("#{BASE_URL}/api/v1/upload/")
    req = Net::HTTP::Post.new(uri)
    req["X-License-Key"] = ENV["LALAL_API_KEY"]
    req["Content-Disposition"] = "attachment; filename=\"#{filename}\""
    req["Content-Type"] = "application/octet-stream"
    req.body = audio_data

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 60) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("StemService#upload failed: HTTP #{response.code} — #{response.body}")
      return nil
    end

    JSON.parse(response.body)["id"]
  rescue => e
    Rails.logger.error("StemService#upload error: #{e.message}")
    nil
  end

  # Submits a stem separation job for the uploaded source_id.
  # Uses the "vocals" stem type to separate vocals from instrumental.
  # Returns a task_id on success, nil on failure.
  def self.submit(source_id)
    uri = URI("#{BASE_URL}/api/v1/split/stem_separator/")
    req = Net::HTTP::Post.new(uri)
    req["X-License-Key"] = ENV["LALAL_API_KEY"]
    req["Content-Type"] = "application/json"
    req.body = {
      split_input: {
        source_id: source_id,
        presets: {
          stem: "vocals",
          splitter: "phoenix",
          encoder_format: "mp3"
        }
      }
    }.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("StemService#submit failed: HTTP #{response.code} — #{response.body}")
      return nil
    end

    JSON.parse(response.body)["task"]&.dig("id")
  rescue => e
    Rails.logger.error("StemService#submit error: #{e.message}")
    nil
  end

  # Polls job status. Returns { vocal_url:, instrumental_url: } when succeeded,
  # nil if still processing or on failure.
  def self.poll(task_id)
    uri = URI("#{BASE_URL}/api/v1/check/")
    req = Net::HTTP::Post.new(uri)
    req["X-License-Key"] = ENV["LALAL_API_KEY"]
    req["Content-Type"] = "application/json"
    req.body = { ids: [ task_id ] }.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("StemService#poll failed: HTTP #{response.code} — #{response.body}")
      return nil
    end

    body = JSON.parse(response.body)
    task = body.dig("result", task_id)
    return nil unless task && task["status"] == "success"

    tracks = task["tracks"] || []
    vocal_url        = tracks.find { |t| t["type"] == "stem" }&.dig("url")
    instrumental_url = tracks.find { |t| t["type"] == "back" }&.dig("url")

    { vocal_url: vocal_url, instrumental_url: instrumental_url }
  rescue => e
    Rails.logger.error("StemService#poll error: #{e.message}")
    nil
  end

  private

  # Downloads raw audio bytes from a CDN URL. Used by upload() before sending to LALAL.AI.
  def self.fetch_audio(url)
    uri = URI(url)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.get(uri.request_uri)
    end
    response.is_a?(Net::HTTPSuccess) ? response.body : nil
  rescue => e
    Rails.logger.error("StemService#fetch_audio error: #{e.message}")
    nil
  end
end
