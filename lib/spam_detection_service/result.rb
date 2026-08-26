module SpamDetectionService
  class Result

    attr_reader :data

    def initialize(hash)
      @data = hash
    end

    def spam?
      data['is_spam']
    end

    def score
      data['score']
    end

    def rules
      data['rules']
    end

  end
end