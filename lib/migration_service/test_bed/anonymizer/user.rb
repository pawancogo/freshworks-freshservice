# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class User
        def initialize
          @mapper = {}
        end

        def anonmyze(data)
          data[:first_name] = Faker::Name.first_name
          data[:last_name] = Faker::Name.last_name
          data[:phone] = Faker::Number.number(digits: 11)
          fake_email = Faker::Internet.email(domain: 'yopmail.com')
          @mapper[fake_email] = data[:email]
          data[:email] = fake_email
          data
        end

        def original_email(fake_email)
          @mapper[fake_email]
        end
      end
    end
  end
end
