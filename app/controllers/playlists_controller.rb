class PlaylistsController < ApplicationController
  before_action :require_login

  def index
    service = SpotifyService.new(current_user)
    @playlists = service.playlists
  rescue SpotifyService::ApiError => e
    @error = e.message
    @playlists = []
  end
end
