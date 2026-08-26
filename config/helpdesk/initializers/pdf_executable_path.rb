# frozen_string_literal: true
# Dirty Hack to fix wicked_pdf binaries issue in staging/production
# # https://github.com/mileszs/wicked_pdf/issues/266
if Rails.env.staging? || Rails.env.production?
        WickedPdf.config = {
                exe_path: '/usr/local/bin/wkhtmltopdf'
        }
end
