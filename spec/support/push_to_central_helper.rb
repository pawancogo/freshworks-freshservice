# frozen_string_literal: true

module PushToCentralHelper

  def expect_log(payload, acc_id, obj_id)
    expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('enqueued', payload, acc_id, obj_id))
    expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('completed', payload, acc_id, obj_id))
  end

  def log_msg(type, payload, acc_id, obj_id)
    uuid_type = "#{type[0]}uid"
    return (/#{uuid_type}:([0-9a-z]{32})-#{payload},ruid:([a-z0-9-]*),a:#{acc_id},id:#{obj_id || '([0-9]{1,15})'},pl:#{payload},r:202,pt:([0-9]*),of:([0-9]*)/) if type.eql?('completed')
    (/#{uuid_type}:([0-9a-z]{32})-#{payload},ruid:([a-z0-9-]*),a:#{acc_id},id:#{obj_id || '([0-9]{1,15})'},pl:#{payload}/)
  end

  def mini_ticket_payload(event)
    {
      "service": "freshservice",
      "account_id": "1",
      "pod": "poduseast1",
      "region": "us-east-1",
      "payload_type": "ticket_#{event}",
      "payload_version": "1.0.0",
      "payload": {
        "model": "Helpdesk::Ticket",
        "actor": {
          "id": 1,
          "name": "Support",
          "type": 0
        },
        "action": event,
        "action_epoch": 1557815744.7277818,
        "event_timestamp": "2019-05-14T06:35:44Z",
        "changes": {
          "model_changes": {},
          "system_changes": [],
          "misc_changes": {}
        },
        "uuid": "80309e74761211e993f04c32759fce6b-ticket_#{event}",
        "account_full_domain": "localhost.freshservice-dev.com",
        "product_push_timestamp": "2019-05-14T12:05:45+05:30",
        "event_info": {
          "ip_address": "127.0.0.1",
          "message_uuid": "65ff1813-40c9-45d7-8f21-46b0de078969",
          "action_in_bhrs": true
        },
        "model_properties": {
          "id": 1,
          "account_id": "1",
          "created_at": "2019-05-14T12:05:43+05:30",
          "updated_at": "2019-05-14T12:05:43+05:30"
        },
        "associations": { }
      }
    }
  end

  def central_v2_payload(payload_type)
    freshpipe_jobs = FreshPipe.jobs.select { |job| job['args'][0]['version'] == 2 }
    v2_params = freshpipe_jobs.select { |job| job['args'][0]['params']['payload_type'] == payload_type }.first['args'][0]['params']
    central_v2 = FreshpipeServices::PushToCentral.new(:central_v2)
    central_v2.safe_send(:build_payload, v2_params.deep_symbolize_keys!)
  end

  # Asserts each key in `search` exists on `central` with the same value (keys in `exclude` are skipped).
  # `updated_at` is always skipped — it is set by the model at serialize time and won't match search snapshots.
  # Uses aggregate_failures so every mismatch is reported with RSpec diffs per key.
  def validate_payload(search, central, exclude = [])
    skip_keys = Array(exclude).map(&:to_s) | ['updated_at']
    aggregate_failures('search payload vs central model_properties') do
      search.each do |key, value|
        next if skip_keys.include?(key.to_s)

        expect(central).to include(key),
                           "central payload is missing key #{key.inspect} (present in search / ES payload)"
        expect(central[key]).to eq(value),
                               "value mismatch for key #{key.inspect}"
      end
    end
  end

  def remove_values_matching_regex(hash, pattern)
    hash.reject { |key, _value| key.to_s.match(pattern) }
  end
end
