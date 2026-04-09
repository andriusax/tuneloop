require "net/http"
require "json"

# Wraps the Mureka API stem separation flow in three steps:
#   1. upload(preview_url) — upload the 30s audio preview, returns a file_id
#   2. submit(file_id)     — queue the stem job, returns a task_id
#   3. poll(task_id)       — check if done, returns { vocal_url:, instrumental_url: } or nil
class StemService
  BASE_URL = "https://api.mureka.ai"

  # Downloads audio from preview_url and uploads it to Mureka.
  # Mureka requires an uploaded file — it cannot search by song name or Spotify ID.
  # Returns the file_id on success, nil on failure.
  def self.upload(preview_url)
    audio_data = fetch_audio(preview_url)
    return nil if audio_data.nil?

    uri      = URI("#{BASE_URL}/v1/files/upload")
    boundary = "----StemUpload#{SecureRandom.hex(8)}"

    # Detect mp3 vs m4a so we send the correct MIME type.
    filename     = preview_url.to_s.include?(".m4a") ? "preview.m4a" : "preview.mp3"
    content_type = preview_url.to_s.include?(".m4a") ? "audio/mp4" : "audio/mpeg"

    # Build multipart body with two parts: the audio file and the purpose field.
    body = "".b
    body << "--#{boundary}\r\n".b
    body << "Content-Disposition: form-data; name=\"file\"; filename=\"#{filename}\"\r\n".b
    body << "Content-Type: #{content_type}\r\n\r\n".b
    body << audio_data.b
    body << "\r\n".b
    body << "--#{boundary}\r\n".b
    body << "Content-Disposition: form-data; name=\"purpose\"\r\n\r\n".b
    body << "audio".b
    body << "\r\n--#{boundary}--\r\n".b

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{ENV["MUREKA_API_KEY"]}"
    req["Content-Type"]  = "multipart/form-data; boundary=#{boundary}"
    req.body = body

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

  # Submits a stem separation job for the uploaded file_id.
  # Mureka processes asynchronously — returns a task_id for polling, nil on failure.
  def self.submit(file_id)
    uri = URI("#{BASE_URL}/v1/song/stem")

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{ENV["MUREKA_API_KEY"]}"
    req["Content-Type"]  = "application/json"
    req.body = { file_id: file_id }.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("StemService#submit failed: HTTP #{response.code} — #{response.body}")
      return nil
    end

    JSON.parse(response.body)["id"]
  rescue => e
    Rails.logger.error("StemService#submit error: #{e.message}")
    nil
  end

  # Checks job status. Returns { vocal_url:, instrumental_url: } when succeeded,
  # nil if still processing or on failure.
  def self.poll(task_id)
    uri = URI("#{BASE_URL}/v1/song/query/#{task_id}")

    req = Net::HTTP::Get.new(uri)
    req["Authorization"] = "Bearer #{ENV["MUREKA_API_KEY"]}"

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("StemService#poll failed: HTTP #{response.code} — #{response.body}")
      return nil
    end

    body = JSON.parse(response.body)
    return nil unless body["status"] == "succeeded"

    first = (body["choices"] || []).first
    return nil if first.nil?

    { vocal_url: first["vocal_url"], instrumental_url: first["instrumental_url"] }
  rescue => e
    Rails.logger.error("StemService#poll error: #{e.message}")
    nil
  end

  private

  # Downloads raw audio bytes from a CDN URL. Used by upload() before sending to Mureka.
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
