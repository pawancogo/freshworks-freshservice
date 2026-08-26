# frozen_string_literal: true

# Add new mime types for use in respond_to blocks:
# Mime::Type.register "text/richtext", :rtf
# Mime::Type.register_alias "text/html", :iphone

Mime::Type.register_alias "text/html", :widget
Mime::Type.register_alias "text/html", :sidepanel
Mime::Type.register_alias "text/html", :all
Mime::Type.register "application/vnd.ms-excel", :xls
Mime::Type.register "application/msword", :doc
Mime::Type.register_alias "text/html", :mob
Mime::Type.register_alias "application/json", :mobile
Mime::Type.register_alias "application/json", :nmobile

# introducing for asset sync
# to upload svgs to S3 with content_type as svg

Mime::Type.register "image/svg+xml", :svg