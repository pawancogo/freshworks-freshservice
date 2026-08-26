# frozen_string_literal: true

module Admin::DebugLogsTestHelper
  def haystack_response
    {'total' => 1,
      'cursor' => [2332, 2323233],
      'results' =>
       [{'product_push_timestamp' => '2022-07-18T18:55:46Z',
         'event_info' =>
          {'message_uuid' => 'ea58970a-25fc-9dac-a52f-7541f05d1667',
           'ams_account_id' => 2915,
           'ip_address' => nil},
         'uuid' => '5a209b2a-9491-428c-84da-844e6d3655e2',
         'actor' => {'name' => 'System', 'type' => 0, 'id' => 0},
         'event_timestamp' => '2022-07-18T18:55:46+00:00',
         'model' => 'DebugLog',
         'action' => 'create',
         'action_epoch' => 1658170546.5274599,
         'model_properties' =>
          {'name' => 'OpManager',
           'id' => '34101',
           'model' => 'Integration',
           'event' => 'alert_create_error',
           'code' => 'bad_request',
           'meta' => "{\"source_id\":30'\"}"
          },
         'associations' => {}
        }]
    }
  end
end
