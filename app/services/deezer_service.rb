require "net/http"
require "json"

class DeezerService
  SEARCH_URL = "https://api.deezer.com/search"

  def self.preview_url(track_name:, artist_name:)
    uri = URI(SEARCH_URL)
    uri.query = URI.encode_www_form(q: "#{track_name} #{artist_name}", limit: 5)

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 10) do |http|
      http.get(uri.request_uri)
    end
    return nil unless response.is_a?(Net::HTTPSuccess)

    results = JSON.parse(response.body)["data"] || []
    results.each { |r| return r["preview"] if r["preview"].present? }
    nil
  rescue => e
    Rails.logger.error("DeezerService: #{e.message}")
    nil
  end
end
