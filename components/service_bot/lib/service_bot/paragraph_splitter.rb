# frozen_string_literal: true

module ServiceBot
  class ParagraphSplitter
    def initialize(paragraph:)
      @paragraph = paragraph
      @output = []
    end
    def sentences
      index = 0
      iterator = 0
      while(index < @paragraph.length) do
        handle_short_sentence(index) && break
        rindex = rindex(index)
        @output << sentence_with_ellipsis(@paragraph[index..(index + rindex)], iterator)
        index += rindex
        iterator += 1
      end
      @output
    end
    def handle_short_sentence(index)
      return unless short_sentence?(index)
      @output << sentence_with_ellipsis(@paragraph[index..-1], 'end')
    end
    def short_sentence?(index)
      @paragraph[index..-1].length < ServiceBot::SNIPPET_LENGTH
    end
    def rindex(index)
      @paragraph[index..(index + ServiceBot::SNIPPET_LENGTH)].rindex(/\s/) || ServiceBot::SNIPPET_LENGTH
    end
    def sentence_with_ellipsis(sentence, index)
      case
      when index.eql?('end')
        "...#{sentence}"
      when index.zero?
        "#{sentence}..."
      else
        "...#{sentence}..." if sentence.present?
      end
    end
  end
end
