require "net/http"
require "json"
require "base64"

class SpotifyService
  class ApiError      < StandardError; end
  class RateLimitError < ApiError; end

  BASE_URL = "https://api.spotify.com/v1"

  def initialize(user)
    @user = user
    refresh_token! if @user.token_expired?
  end

  def playlists
    get("/me/playlists?limit=50")["items"] || []
  end

  def saved_tracks
    # Spotify paginates in pages of up to 50. We follow the "next" URL until
    # there are no more pages, collecting every saved track.
    items = []
    path  = "/me/tracks?limit=50"

    loop do
      page  = get(path)
      items.concat(page["items"] || [])
      break if page["next"].blank?
      # "next" is a full URL — strip the base so our get() method can use it
      path = page["next"].sub(BASE_URL, "")
    end

    items
  end

  private

  def get(path)
    uri = URI("#{BASE_URL}#{path}")
    req = Net::HTTP::Get.new(uri)
    req["Authorization"] = "Bearer #{@user.access_token}"

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }

    unless response.is_a?(Net::HTTPSuccess)
      raise RateLimitError, "Spotify API returned #{response.code}" if response.code == "429"
      raise ApiError, "Spotify API returned #{response.code}"
    end

    JSON.parse(response.body)
  end

  def refresh_token!
    return unless @user.refresh_token.present?

    client_id     = ENV.fetch("SPOTIFY_CLIENT_ID")
    client_secret = ENV.fetch("SPOTIFY_CLIENT_SECRET")
    credentials   = Base64.strict_encode64("#{client_id}:#{client_secret}")

    uri = URI("https://accounts.spotify.com/api/token")
    req = Net::HTTP::Post.new(uri)
    req["Authorization"]  = "Basic #{credentials}"
    req["Content-Type"]   = "application/x-www-form-urlencoded"
    req.body = URI.encode_www_form(
      grant_type:    "refresh_token",
      refresh_token: @user.refresh_token
    )

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }

    raise ApiError, "Token refresh failed (#{response.code})" unless response.is_a?(Net::HTTPSuccess)

    data = JSON.parse(response.body)
    @user.update!(
      access_token:      data["access_token"],
      token_expires_at:  Time.current + data["expires_in"].to_i.seconds,
      refresh_token:     data.fetch("refresh_token", @user.refresh_token)
    )
  end
end
