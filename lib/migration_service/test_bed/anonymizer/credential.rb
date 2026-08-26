# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class Credential
        def initialize
          @mapper = {}
        end

        def anonmyze(data)
          # Replace the name with a fake credential name
          fake_name = "#{Faker::Lorem.word.capitalize}_Credential_#{Faker::Number.number(digits: 3)}"
          @mapper[fake_name] = data[:name]
          data[:name] = fake_name

          # Replace the credential_data with anonymized version
          data[:credential_data] = "{\"credentials\":{\"grant_type\":1,\"req_type\":1,\"app_name\":\"...\",\"username\":\"agent1@yopmail.com\",\"password\":\"AMUHPfnPLxwxAqj0snPehv2Y2WANRdvY9CBUwxlqJpZK5MpJoOq6rOwb1gMO\\nIrZhCX160MV+NKG2AHGUU0DHLVLiflVknHSf6yMpbS6zTN/JX9GV0FX9fLSY\\nq+POm3pI7bPCXVtuobovjzJqyY9/DgNlWOB2+d57SjV2SS/WDliby1pERrZL\\n1VlAEM38OwGe71WYZFJB6bfWlGKq/1JC+loo05AYDwpiZPRAAGpc+0Ei5444\\nHxcpNcG4paKx3mt3G+cK68qJifhpt/mLvTskCtfDUXbl8KfZvH0h637xTj0q\\n2lM1lXQd6633aAKWz/YGdJThxp7DTJu6Bp6+yhaWeQ==\\n\"}}"

          data
        end

        def original_name(fake_name)
          @mapper[fake_name]
        end
      end
    end
  end
end
