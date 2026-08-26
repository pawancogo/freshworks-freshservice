require 'barby/barcode/code_128'
require 'barby/outputter/png_outputter'
require 'barby/barcode/qr_code'

module Asset::BarcodeUtil
  def generate_barcode(args, layout_props = nil)
    begin
      if args.present?
        barcode = get_barcode(args, layout_props)
        str = 'data:image/png;base64,' + Base64.encode64(barcode)
        message = { success: true, errors: '', image_url: str }
      else
        message = { success: false, errors: '', image_url: '' }
      end
    rescue Exception => e
      message = { success: false, errors: e.message, image_url: '' }
    end
    message
  end

  def get_barcode(args, layout_props = nil)
    if layout_props.present?
      if layout_props[:ald_qrcode_values].present?
        Barby::QrCode.new(args, size: 4).to_png(xdim: 5, height: layout_props[:ald_qrcode_values]['H'] ? layout_props[:ald_qrcode_values]['H'] : 60, margin: 0)
      else
        Barby::Code128B.new(args).to_png(height: layout_props[:ald_barcode_values]['H'] ? layout_props[:ald_barcode_values]['H'] : 60, margin: 0)
      end
    else
      Barby::Code128B.new(args).to_png(height: 60, margin: 0)
    end
  end

  def generate_barcodes(items, layout_props = nil)
    barcodes = []
    items.each do |item|
      message = generate_barcode(item['asset_tag'], layout_props)
      message[:asset_value] = item['asset_tag']
      message[:txt_val] = Liquid::Template.parse(layout_props[:ald_text_values]['text_value']).render('asset' => item) if layout_props.present?
      barcodes.push(message)
    end
    layout_props[:asset_host_url] = asset_host_url if layout_props.present?
    { barcodes: barcodes, layoutProps: layout_props }
  end
end
