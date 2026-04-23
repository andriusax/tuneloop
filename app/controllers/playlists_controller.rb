class PlaylistsController < ApplicationController
  before_action :require_login

  def index
    service = SpotifyService.new(current_user)
    @playlists = service.playlists
  rescue SpotifyService::ApiError => e
    @error = e.message
    @playlists = []
  end

  def show
    service = SpotifyService.new(current_user)
    playlists = service.playlists
    @playlist = playlists.find { |p| p["id"] == params[:id] }
    @tracks   = service.playlist_tracks(params[:id])
  rescue SpotifyService::ApiError => e
    @error = e.message.include?("403") ? "Spotify doesn't allow access to this playlist's tracks (it may be a Spotify-curated playlist)." : e.message
    @tracks = []
  end
end
