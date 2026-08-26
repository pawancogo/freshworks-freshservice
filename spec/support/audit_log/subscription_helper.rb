# frozen_string_literal: true

def mock_subscription_response(action, options = [])
  {
    'links': [],
    'data': subscription_data(action, options)
  }
end

private

def subscription_data(action, options)
  [{
    'actor': {
      'name': 'System'
    },
    'action': action,
    'timestamp': 3.days.ago.to_f,
    'content': {
      'type': 'subscription',
      'properties': {
        'id': 21,
        'name': 'test sub',
        'deleted': action.eql?(:destroy),
        'actor': {
          'name': 'System'
        }
      },
      'changes': subscription_content(action, options)
    }
  }]
end

def subscription_content(action, options)
  case action.to_sym
  when :update
    {
      'card_number': [nil, 'test'],
      'state': [nil, 'subscription tasks'],
      'amount': %w(USD INR),
      'renewal_period': 1
    }
  end
end
