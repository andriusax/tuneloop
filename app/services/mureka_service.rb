class MurekaService
  # Stores the Mureka API base URL as a constant.
  BASE_URL = "https://api.mureka.ai"

  # Builds a descriptive prompt string from a TrackAnalysis record's audio features.
  # Each feature is mapped to human-readable descriptors for Mureka to interpret.
  def self.build_prompt(analysis)
    descriptors = []

    # Tempo: BPM mapped to slow/mid/fast
    descriptors << case analysis.tempo
    when 0..90   then "slow tempo (#{analysis.tempo.round} BPM)"
    when 90..120 then "mid tempo (#{analysis.tempo.round} BPM)"
    else              "fast tempo (#{analysis.tempo.round} BPM)"
    end

    # Energy: 0-1 scale, how intense and active the track feels
    descriptors << case analysis.energy
    when 0..0.3 then "low energy, calm"
    when 0.3..0.7 then "moderate energy"
    else "high energy, intense"
    end

    # Danceability: 0-1 scale, how suitable for dancing
    descriptors << (analysis.danceability > 0.6 ? "danceable" : "not danceable")

    # Valence: 0-1 scale, musical positivity/happiness
    descriptors << case analysis.valence
    when 0..0.3 then "dark, melancholic mood"
    when 0.3..0.6 then "bittersweet, neutral mood"
    else "positive, happy mood"
    end

    # Acousticness: 0-1 scale, likelihood of being acoustic
    descriptors << (analysis.acousticness > 0.5 ? "acoustic" : "electronic")

    # Instrumentalness: 0-1 scale, predicts whether track has no vocals
    descriptors << (analysis.instrumentalness > 0.5 ? "instrumental, no vocals" : "with vocals")

    # Liveness: 0-1 scale, presence of audience in the recording
    descriptors << (analysis.liveness > 0.8 ? "live recording" : "studio recording")

    # Loudness: typically -60 to 0 dB
    descriptors << (analysis.loudness > -8 ? "loud" : "quiet")

    descriptors.join(", ")
  end

  # Class method (called as MurekaService.generate(...)), takes a prompt keyword argument.
  # Submits an instrumental generation request to Mureka and returns a task_id for polling later.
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
