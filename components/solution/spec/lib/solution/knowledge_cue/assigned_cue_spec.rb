# frozen_string_literal: true

RSpec.describe Solution::KnowledgeCue::AssignedCue do
  describe "#initialize" do
    it "sets ticket_id from reference when not passed in ml_response" do
      ml_response = { summary_text: "Sample Text", id: 98765, source_reference: "fs-ticket::67890"}
      assigned_cue = Solution::KnowledgeCue::AssignedCue.new(ml_response)
      expect(assigned_cue.ticket_id).to eq(67890)
    end
    it "sets ticket_id to nil when source_reference and ticket_id not present" do
      ml_response = { summary_text: "Sample Text", id: 11111 }
      assigned_cue = Solution::KnowledgeCue::AssignedCue.new(ml_response)
      expect(assigned_cue.ticket_id).to be_nil
    end
    it "sets all passed values" do
      ml_response = { ticket_id: 12345, summary_text: "Sample Text", id: 54321, source_reference: "fs-ticket::12345" }
      assigned_cue = Solution::KnowledgeCue::AssignedCue.new(ml_response)
      expect(assigned_cue.ticket_id).to eq(12345)
      expect(assigned_cue.summary_text).to eq("Sample Text")
      expect(assigned_cue.id).to eq(54321)
    end
  end
end
