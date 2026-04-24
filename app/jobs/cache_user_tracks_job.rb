class CacheUserTracksJob < ApplicationJob
  queue_as :default

  retry_on SpotifyService::RateLimitError, wait: 30.seconds, attempts: 5

  CACHE_KEY_PREFIX   = "user_saved_tracks_"
  RUNNING_KEY_PREFIX = "user_tracks_job_running_"
  CACHE_TTL          = 6.hours
  RUNNING_TTL        = 30.minutes

  def perform(user_id)
    running_key = self.class.running_key(user_id)
    return if Rails.cache.exist?(running_key)

    Rails.cache.write(running_key, true, expires_in: RUNNING_TTL)

    begin
      user = User.find_by(id: user_id)
      return unless user

      service   = SpotifyService.new(user)
      all_items = service.saved_tracks

      Rails.cache.write(cache_key(user_id), all_items, expires_in: CACHE_TTL)
      Rails.cache.delete(running_key)

      Turbo::StreamsChannel.broadcast_replace_to(
        "user_#{user_id}_saved_tracks",
        target:  "saved_tracks",
        partial: "tracks/table",
        locals:  { tracks: all_items, loading_more: false }
      )
    rescue SpotifyService::RateLimitError
      Rails.cache.write(running_key, true, expires_in: RUNNING_TTL)
      raise
    rescue SpotifyService::ApiError => e
      Rails.logger.error("CacheUserTracksJob failed for user #{user_id}: #{e.message}")
      Rails.cache.delete(running_key)
    end
  end

  def self.cache_key(user_id)   = "#{CACHE_KEY_PREFIX}#{user_id}"
  def self.running_key(user_id) = "#{RUNNING_KEY_PREFIX}#{user_id}"
  def cache_key(user_id)        = self.class.cache_key(user_id)
end
