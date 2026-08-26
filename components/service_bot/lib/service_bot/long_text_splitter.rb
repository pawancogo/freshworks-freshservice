# frozen_string_literal: true
module ServiceBot
  class LongTextSplitter
    def initialize(text:)
      @text = text
      @output = []
    end
    def sentences
      @text.split("\n").map do |paragraph|
        (paragraph.length < ServiceBot::SNIPPET_LENGTH) ? handle_short_para(paragraph) : handle_long_para(paragraph)
      end
      @output.reject(&:blank?)
    end
    def handle_short_para(paragraph)
      @output << paragraph
    end
    def handle_long_para(paragraph)
      @output = @output + ServiceBot::ParagraphSplitter.new(paragraph: paragraph).sentences
    end
  end
end
