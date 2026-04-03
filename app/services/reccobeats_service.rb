require "net/http"
require "json"

class ReccobeatsService
  API_URL             = "https://api.reccobeats.com/v1/analysis/audio-features"
  RECOMMENDATIONS_URL = "https://api.reccobeats.com/v1/track/recommendation"

  # Fetch audio from a URL, then POST it to ReccoBeats.
  # Returns a hash of features, or nil if anything goes wrong.
  def self.analyse(preview_url)
    audio_data = fetch_audio(preview_url)
    return nil if audio_data.nil?

    post_to_api(audio_data, url: preview_url)
  end

  # Look up similar tracks by Spotify track ID. Returns an array of track hashes.
  def self.recommendations(spotify_track_id, size: 10)
    uri = URI(RECOMMENDATIONS_URL)
    uri.query = URI.encode_www_form(seeds: spotify_track_id, size: size)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 15) do |http|
      http.get(uri.request_uri)
    end
    return [] unless response.is_a?(Net::HTTPSuccess)
    JSON.parse(response.body)["content"] || []
  rescue => e
    Rails.logger.error("ReccobeatsService: recommendations failed — #{e.message}")
    []
  end

  private

  def self.fetch_audio(url)
    uri = URI(url)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.get(uri.request_uri)
    end
    response.is_a?(Net::HTTPSuccess) ? response.body : nil
  rescue => e
    Rails.logger.error("ReccobeatsService: audio fetch failed — #{e.message}")
    nil
  end

  def self.post_to_api(audio_data, url: nil)
    uri      = URI(API_URL)
    boundary = "----ReccoBeats#{SecureRandom.hex(8)}"

    # Detect file type from URL so we send the right Content-Type.
    # iTunes previews are .m4a (AAC); Spotify previews are .mp3.
    if url.to_s.include?(".m4a")
      content_type = "audio/mp4"
      filename     = "preview.m4a"
    else
      content_type = "audio/mpeg"
      filename     = "preview.mp3"
    end

    # Build multipart/form-data body in binary encoding.
    body = "".b
    body << "--#{boundary}\r\n".b
    body << "Content-Disposition: form-data; name=\"audioFile\"; filename=\"#{filename}\"\r\n".b
    body << "Content-Type: #{content_type}\r\n\r\n".b
    body << audio_data.b
    body << "\r\n--#{boundary}--\r\n".b

    req = Net::HTTP::Post.new(uri)
    req["Content-Type"] = "multipart/form-data; boundary=#{boundary}"
    req.body = body

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 30) do |http|
      http.request(req)
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("ReccobeatsService: API returned #{response.code} — #{response.body}")
      return nil
    end

    JSON.parse(response.body)
  rescue => e
    Rails.logger.error("ReccobeatsService: API call failed — #{e.message}")
    nil
  end
end
