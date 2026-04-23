class SpotifyService
  class ApiError       < StandardError; end
  class RateLimitError < ApiError; end

  BASE_URL = "https://api.spotify.com/v1/"

  def initialize(user)
    @user = user
    refresh_token! if @user.token_expired?
    @conn = Faraday.new(url: BASE_URL) do |f|
      f.headers["Authorization"] = "Bearer #{@user.access_token}"
    end
  end

  def playlists
    response = @conn.get("me/playlists?limit=50")
    raise_errors(response)
    JSON.parse(response.body)["items"] || []
  end

  def playlist_tracks(playlist_id)
    items = []
    path  = "playlists/#{playlist_id}/tracks?limit=50"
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

  def tracks(ids)
    return [] if ids.empty?
    response = @conn.get("tracks?ids=#{ids.first(50).join(",")}")
    if response.success?
      JSON.parse(response.body)["tracks"]&.compact || []
    else
      # Batch endpoint restricted — fetch individually in parallel
      threads = ids.first(50).map do |id|
        Thread.new { fetch_track(id) }
      end
      threads.map(&:value).compact
    end
  end

  def tracks_saved?(ids)
    return [] if ids.empty?
    response = @conn.get("me/tracks/contains?ids=#{ids.first(50).join(",")}")
    return Array.new(ids.size, false) unless response.success?
    JSON.parse(response.body)
  end

  def save_track(id)
    response = @conn.put("me/tracks") do |req|
      req.headers["Content-Type"] = "application/json"
      req.body = JSON.generate({ ids: [ id ] })
    end
    response.success?
  end

  def saved_tracks
    items = []
    path  = "me/tracks?limit=50"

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

  def first_saved_tracks
    response = @conn.get("me/tracks?limit=50")
    raise_errors(response)
    JSON.parse(response.body)["items"] || []
  end

  private

  def fetch_track(id)
    response = @conn.get("tracks/#{id}")
    response.success? ? JSON.parse(response.body) : nil
  rescue StandardError
    nil
  end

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
