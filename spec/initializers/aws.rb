# frozen_string_literal: true
Aws.config[:sqs] = {
  stub_responses: {
    get_queue_url: {
      queue_url: 'https://sqs.us-east-1.amazonaws.com/123456789012/sample-queue'
    }
  }
}
