class GenerateMurekaTrackJob < ApplicationJob
  queue_as :default

  # How long to wait between each poll attempt (seconds)
  POLL_INTERVAL = 5
  # Maximum number of poll attempts before giving up (~3 minutes total)
  MAX_POLL_ATTEMPTS = 36

  def perform(analysis_id)
    analysis = TrackAnalysis.find_by(id: analysis_id)
    return unless analysis

    # Build a descriptive prompt from the track's audio features
    prompt = MurekaService.build_prompt(analysis)

    # Submit the generation request to Mureka, get back a task_id
    task_id = MurekaService.generate(prompt: prompt)

    # If Mureka didn't return a task_id, the request failed — mark as failed and stop.
    unless task_id
      analysis.update_column(:mureka_status, "failed")
      return
    end

    # Poll until the song is ready or we hit the maximum attempts
    MAX_POLL_ATTEMPTS.times do
      sleep POLL_INTERVAL

      url = MurekaService.poll(task_id: task_id)

      if url
        # Generation succeeded — save the MP3 URL and mark as succeeded
        analysis.update!(mureka_song_url: url, mureka_status: "succeeded")
        return
      end
    end

    # If we exhausted all attempts without a result, mark as failed
    Rails.logger.error("GenerateMurekaTrackJob timed out for analysis #{analysis_id}")
    analysis.update_column(:mureka_status, "failed")
  end
end
