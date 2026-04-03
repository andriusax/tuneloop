require "net/http"
require "json"

class ItunesService
  SEARCH_URL = "https://itunes.apple.com/search"

  # Search iTunes for a track and return a 30s preview URL, or nil if not found.
  def self.preview_url(track_name:, artist_name:)
    query = "#{track_name} #{artist_name}"
    uri   = URI(SEARCH_URL)
    uri.query = URI.encode_www_form(term: query, media: "music", entity: "song", limit: 5)

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.get(uri.request_uri) }
    return nil unless response.is_a?(Net::HTTPSuccess)

    results = JSON.parse(response.body)["results"] || []

    # Pick the first result that has a preview URL
    results.each do |r|
      url = r["previewUrl"]
      return url if url.present?
    end

    nil
  end
end
