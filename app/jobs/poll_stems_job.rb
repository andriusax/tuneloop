# Polls Mureka for the result of a stem separation job.
# If the job is still processing, re-enqueues itself after 15 seconds.
# Once succeeded, saves the vocal and instrumental URLs on the TrackAnalysis.
class PollStemsJob < ApplicationJob
  queue_as :default

  # Maximum number of poll attempts before giving up (~10 minutes total).
  MAX_ATTEMPTS = 20

  def perform(track_analysis_id, attempt: 1)
    analysis = TrackAnalysis.find(track_analysis_id)

    # Guard: stop polling if the job was cancelled or already completed.
    return unless analysis.stem_status == "processing"

    # Give up if we've exceeded the max attempts to avoid polling indefinitely.
    if attempt > MAX_ATTEMPTS
      analysis.update_column(:stem_status, "failed")
      return
    end

    result = StemService.poll(analysis.stem_task_id)

    if result.nil?
      # Still processing — re-enqueue with incremented attempt counter.
      PollStemsJob.set(wait: 15.seconds).perform_later(track_analysis_id, attempt: attempt + 1)
    else
      # Succeeded — save both stem URLs and mark as complete.
      analysis.update_columns(
        vocal_stem_url:        result[:vocal_url],
        instrumental_stem_url: result[:instrumental_url],
        stem_status:           "succeeded"
      )
    end
  end
end
