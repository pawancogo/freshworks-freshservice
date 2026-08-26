class ExportContact < BaseWorker

    sidekiq_options queue: :export_contact, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

    def perform(args)
      begin
        user = Account.current.users.find(args[:user])
        user.make_current
        I18n.locale = (user and user.language) ? user.language : Account.current.language
        customer_export = ::Export::Customer.new(args[:csv_hash], args[:portal_url], "contact")
        customer_export.export_data(args[:all_contacts], args[:client_ip], args[:data_hash])
      ensure
        I18n.locale = I18n.default_locale
      end
    end
end