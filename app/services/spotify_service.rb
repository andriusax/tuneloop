class SpotifyService
  class ApiError       < StandardError; end
  class RateLimitError < ApiError; end

  BASE_URL = "https://api.spotify.com/v1"

  def initialize(user)
    @user = user
    refresh_token! if @user.token_expired?
    @conn = Faraday.new(url: BASE_URL) do |f|
      f.headers["Authorization"] = "Bearer #{@user.access_token}"
    end
  end

  def playlists
    response = @conn.get("/me/playlists?limit=50")
    raise_errors(response)
    JSON.parse(response.body)["items"] || []
  end

  def saved_tracks
    items = []
    path  = "/me/tracks?limit=50"

    loop do
      response = @conn.get(path)
      raise_errors(response)
      page = JSON.parse(response.body)
      items.concat(page["items"] || [])
      break if page["next"].blank?
      path = page["next"].sub(BASE_URL, "")
    end

    items
  end

  private

  def raise_errors(response)
    return if response.success?
    raise RateLimitError, "Spotify rate limited (429)" if response.status == 429
    raise ApiError, "Spotify API returned #{response.status}"
  end

  def refresh_token!
    return unless @user.refresh_token.present?

    credentials = Base64.strict_encode64(
      "#{ENV.fetch("SPOTIFY_CLIENT_ID")}:#{ENV.fetch("SPOTIFY_CLIENT_SECRET")}"
    )
    response = Faraday.post(
      "https://accounts.spotify.com/api/token",
      { grant_type: "refresh_token", refresh_token: @user.refresh_token },
      { "Authorization" => "Basic #{credentials}", "Content-Type" => "application/x-www-form-urlencoded" }
    )

    raise ApiError, "Token refresh failed (#{response.status})" unless response.success?

    data = JSON.parse(response.body)
    @user.update!(
      access_token:     data["access_token"],
      token_expires_at: Time.current + data["expires_in"].to_i.seconds,
      refresh_token:    data.fetch("refresh_token", @user.refresh_token)
    )
  end
end
