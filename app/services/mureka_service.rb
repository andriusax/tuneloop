class MurekaService
  # Stores the Mureka API base URL as a constant.
  BASE_URL = "https://api.mureka.ai"

  # Class method (called as MurekaService.generate(...)), takes a prompt keyword argument.
  # Submits a song generation request to Mureka and returns a task_id for polling later.
  def self.generate(prompt:)
    # Sends a POST request to Mureka's instrumental endpoint — no lyrics required.
    # We describe the audio features as a style/mood prompt instead.
    response = Faraday.post("#{BASE_URL}/v1/instrumental/generate",
      { prompt: prompt }.to_json,
      { "Authorization" => "Bearer #{ENV.fetch("MUREKA_API_KEY")}", "Content-Type" => "application/json" }
    )

    # If the response isn't a 2xx, logs the error and returns nil.
    unless response.success?
      Rails.logger.error("MurekaService#generate failed: HTTP #{response.status} - #{response.body}")
      return nil
    end

    # Parses the JSON response and extracts the id field — this is the task_id we need for polling.
    JSON.parse(response.body)["id"]
  rescue => e
    # Catches any unexpected errors (network failures etc.), logs them, returns nil.
    Rails.logger.error("MurekaService#generate error: #{e.message}")
    nil
  end

  # Class method (called as MurekaService.poll(...)), takes a task_id keyword argument.
  # Checks if the song generation is complete and returns the song URL, or nil if still processing.
  def self.poll(task_id:)
    # Sends a GET request to the query endpoint with the task_id in the URL and auth header.
    response = Faraday.get("#{BASE_URL}/v1/instrumental/query/#{task_id}",
      nil,
      { "Authorization" => "Bearer #{ENV.fetch("MUREKA_API_KEY")}" }
    )

    # If the response isn't a 2xx, logs the error and returns nil.
    unless response.success?
      Rails.logger.error("MurekaService#poll failed: HTTP #{response.status} - #{response.body}")
      return nil
    end

    body = JSON.parse(response.body)

    # If the status isn't "succeeded" yet (still generating), return nil.
    return nil unless body["status"] == "succeeded"

    # Gets the array of generated songs, picks the first one, and extracts its MP3 URL.
    # The &. is a safe navigation operator — returns nil if songs.first is nil rather than crashing.
    songs = body["choices"] || []
    songs.first&.dig("url")
  rescue => e
    # Catches any unexpected errors (network failures etc.), logs them, returns nil.
    Rails.logger.error("MurekaService#poll error: #{e.message}")
    nil
  end
end
