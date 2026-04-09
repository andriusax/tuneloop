# Handles the first two stages of stem separation:
#   1. Upload the track's preview audio to Mureka
#   2. Submit the stem job and save the returned task_id
#   3. Enqueue PollStemsJob to check progress asynchronously
#
# Enqueued when the user clicks "Split Stems" on the track analysis page.
class GenerateStemsJob < ApplicationJob
  queue_as :default

  def perform(track_analysis_id)
    analysis = TrackAnalysis.find(track_analysis_id)

    # Guard: skip if already processing or completed.
    return if analysis.stem_status.in?(%w[processing succeeded])

    # Mark as processing so the UI can show a spinner.
    analysis.update_column(:stem_status, "processing")

    # Upload the 30s preview audio to Mureka and get back a file_id.
    file_id = StemService.upload(analysis.preview_url)
    if file_id.nil?
      analysis.update_column(:stem_status, "failed")
      return
    end

    # Submit the stem separation job to Mureka and get back a task_id.
    task_id = StemService.submit(file_id)
    if task_id.nil?
      analysis.update_column(:stem_status, "failed")
      return
    end

    # Save the task_id so PollStemsJob can pick up where we left off.
    analysis.update_column(:stem_task_id, task_id)

    # Hand off to the polling job — check after 30s to give Mureka time to process.
    PollStemsJob.set(wait: 30.seconds).perform_later(track_analysis_id)
  end
end
