class TracksController < ApplicationController
  before_action :require_login

  def preview
    url = DeezerService.preview_url(track_name: params[:track_name], artist_name: params[:artist_name])
    render json: { url: url }
  end

  def index
    cached = Rails.cache.read(CacheUserTracksJob.cache_key(current_user.id))

    if cached
      @tracks = cached
    else
      @tracks = SpotifyService.new(current_user).first_saved_tracks
      @loading_more = @tracks.any?

      unless Rails.cache.exist?(CacheUserTracksJob.running_key(current_user.id))
        CacheUserTracksJob.perform_later(current_user.id)
      end
    end
  rescue => e
    @error  = e.message
    @tracks = []
  end

  def sync
    Rails.cache.delete(CacheUserTracksJob.cache_key(current_user.id))
    Rails.cache.delete(CacheUserTracksJob.running_key(current_user.id))
    CacheUserTracksJob.perform_later(current_user.id)
    redirect_to tracks_path, notice: "Syncing your library…"
  end
end
