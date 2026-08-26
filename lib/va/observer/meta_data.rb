# frozen_string_literal: true
module Va
  module Observer
    module MetaData
      META_SAVE_FILE_NAME = 'workflow_meta_data/%{wf_jid}_%{id}.txt'

      def file_name
        META_SAVE_FILE_NAME % { wf_jid: Current.wf_jid, id: id }
      end

      def metadata_file?
        CloudAdapter::Storage.exists?(file_name, S3_CONFIG[:bucket])
      end

      def save_metadata
        return false unless system_trigger? && Current.wf_locked
        Rails.logger.info("METASAVE:: model changes - #{model_changes}")
        write_metadata
        return true
      end

      def write_metadata
        begin
          CloudAdapter::Storage.store(file_name, Marshal.dump(fetch_saved_changes), S3_CONFIG[:bucket])
        rescue Exception => e
          Rails.logger.info("Error while marshal dump for metasave account: #{Account.current.id}, error: #{e.inspect} - wf_process_id - #{Current.wf_process_id} wf_jid - #{Current.wf_jid}")
        end
      end

      def read_metadata
        return model_changes unless system_trigger? && metadata_file?
        begin
          result = fetch_saved_changes
          delete_metadata
          result
        rescue Exception => e
          Rails.logger.info("Error while marshal load for metasave account: #{Account.current.id}, error: #{e.inspect} - wf_process_id - #{Current.wf_process_id} wf_jid - #{Current.wf_jid}")
        end
      end

      def load_metadata
        begin
          Marshal.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
        rescue Aws::S3::Errors::NoSuchKey => _e
          {}
        end
      end

      def delete_metadata
        CloudAdapter::Storage.delete(file_name, S3_CONFIG[:bucket])
      end

      def fetch_saved_changes
        saved_metadata = load_metadata
        merged_hash = model_changes.dup
        saved_metadata.each do |key, value|
          if merged_hash.key?(key)
            no_change = value[0] == merged_hash[key][1]
            no_change ? merged_hash.delete(key) : merged_hash[key] = [value[0], merged_hash[key][1]]
          else
            merged_hash[key] = value
          end
        end
        return merged_hash
      end
    end
  end
end
