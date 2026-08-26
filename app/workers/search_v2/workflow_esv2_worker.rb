class SearchV2::WorkflowEsv2Worker < SearchV2::SearchPoller
  sidekiq_options queue: :workflow_esv2
end