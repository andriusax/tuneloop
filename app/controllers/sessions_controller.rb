require "net/http"
require "json"
require "base64"
require "securerandom"

class SessionsController < ApplicationController
  SPOTIFY_AUTH_URL  = "https://accounts.spotify.com/authorize"
  SPOTIFY_TOKEN_URL = "https://accounts.spotify.com/api/token"
  SPOTIFY_API_URL   = "https://api.spotify.com/v1/me"
  SCOPES = "user-read-private user-read-email playlist-read-private user-library-read"

  def new
    redirect_to dashboard_path if current_user
  end

  def authorize
    state = SecureRandom.hex(16)
    session[:spotify_oauth_state] = state

    params = URI.encode_www_form(
      client_id:     ENV.fetch("SPOTIFY_CLIENT_ID"),
      response_type: "code",
      redirect_uri:  ENV.fetch("SPOTIFY_REDIRECT_URI"),
      scope:         SCOPES,
      state:         state
    )

    redirect_to "#{SPOTIFY_AUTH_URL}?#{params}", allow_other_host: true
  end

  def create
    # Verify state to prevent CSRF
    if params[:state] != session.delete(:spotify_oauth_state)
      return redirect_to root_path, alert: "Login failed: state mismatch."
    end

    if params[:error].present?
      return redirect_to root_path, alert: "Spotify login failed: #{params[:error]}"
    end

    # Exchange code for tokens
    tokens = exchange_code(params[:code])
    return redirect_to root_path, alert: "Could not get access token." unless tokens

    # Fetch user profile
    profile = fetch_profile(tokens["access_token"])
    return redirect_to root_path, alert: "Could not fetch Spotify profile." unless profile

    user = User.find_or_initialize_by(spotify_id: profile["id"])

    user.update!(
      email:            profile["email"],
      display_name:     profile["display_name"],
      image_url:        profile.dig("images", 0, "url"),
      access_token:     tokens["access_token"],
      refresh_token:    tokens["refresh_token"] || user.refresh_token,
      token_expires_at: Time.current + tokens["expires_in"].to_i.seconds,
      followers_count:  profile.dig("followers", "total") || 0,
      country:          profile["country"],
      product:          profile["product"]
    )

    session[:user_id] = user.id

    CacheUserTracksJob.perform_later(user.id)
    redirect_to dashboard_path, notice: "Welcome back, #{user.display_name}!"
  rescue => e
    Rails.logger.error("OAuth error: #{e.message}")
    redirect_to root_path, alert: "Authentication failed. Please try again."
  end

  def destroy
    session.delete(:user_id)
    redirect_to root_path, notice: "You have been logged out."
  end

  def failure
    redirect_to root_path, alert: "Spotify login failed: #{params[:message]&.humanize}"
  end

  private

  def exchange_code(code)
    uri = URI(SPOTIFY_TOKEN_URL)
    req = Net::HTTP::Post.new(uri)
    credentials = Base64.strict_encode64(
      "#{ENV.fetch("SPOTIFY_CLIENT_ID")}:#{ENV.fetch("SPOTIFY_CLIENT_SECRET")}"
    )
    req["Authorization"] = "Basic #{credentials}"
    req["Content-Type"]  = "application/x-www-form-urlencoded"
    req.body = URI.encode_www_form(
      grant_type:   "authorization_code",
      code:         code,
      redirect_uri: ENV.fetch("SPOTIFY_REDIRECT_URI")
    )
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |h| h.request(req) }
    return nil unless response.is_a?(Net::HTTPSuccess)
    JSON.parse(response.body)
  rescue => e
    Rails.logger.error("Token exchange failed: #{e.message}")
    nil
  end

  def fetch_profile(access_token)
    uri = URI(SPOTIFY_API_URL)
    req = Net::HTTP::Get.new(uri)
    req["Authorization"] = "Bearer #{access_token}"
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |h| h.request(req) }
    return nil unless response.is_a?(Net::HTTPSuccess)
    JSON.parse(response.body)
  rescue => e
    Rails.logger.error("Profile fetch failed: #{e.message}")
    nil
  end
end
