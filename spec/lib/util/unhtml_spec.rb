# frozen_string_literal: true

require 'spec_helper'

describe 'unhtml_test.rb' do
  include Utils::Unhtml
  include Utils::Sanitizer

  it 'unesacpe_html_string_for should escape html string to plain string' do
    sample_value_containing_ampersand = 'test &amp; play'
    sanitized_val = unesacpe_html_string_for sample_value_containing_ampersand
    sanitized_val.should eql 'test & play'
  end

  it 'unesacpe_html_string_for should not give error while passing value other than string' do
    numeric_val = 123
    sanitized_val = unesacpe_html_string_for numeric_val
    sanitized_val.should eql numeric_val
  end

  it 'test whether body_html_with_tags_renamed is going to make link with noreferrer when passed is_link_attr as true' do
    str = 'check my website www.example.com'
    html_str = body_html_with_tags_renamed(str, true)
    html_str.should eql('<div>check my website <a href="http://www.example.com" rel="noreferrer">www.example.com</a></div>')
  end

  it 'test whether body_html_with_tags_renamed is going to make link without is_link_attr argument' do
    str = 'check my website www.example2.com'
    html_str = body_html_with_tags_renamed(str)
    html_str.should eql('<div>check my website <a href="http://www.example2.com">www.example2.com</a></div>')
  end

  it 'test whether body_html_with_tags_renamed is going to change del tag to span' do
    str = '<del>check</del>'
    html_str = body_html_with_tags_renamed(str)
    html_str.should eql('<span>check</span>')
  end

  it 'test whether body_html_with_tags_renamed is going to change p tag to div' do
    str = '<p>check</p>'
    html_str = body_html_with_tags_renamed(str)
    html_str.should eql('<div>check</div>')
  end

  it 'sets the plain text version with &nbsp; replaced by space' do
    description_with_nbsp = '<div>Test description&nbsp;</div>'
    attributes = { ticket_body_attributes: { description_html: description_with_nbsp }}
    result = sanitize_body_hash(attributes, :ticket_body_attributes, :description)

    allow(Helpdesk::HtmlSanitizer).to receive(:clean).and_return(description_with_nbsp)
    allow(Rinku).to receive(:auto_link).and_return(description_with_nbsp)
    allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Test description&nbsp;')

    expect(result[:ticket_body_attributes][:description]).to eq('Test description ')
  end

  it 'sets the plain text version without &nbsp;' do
    description_without_nbsp = '<div>Test description without nbsp</div>'
    attributes = { ticket_body_attributes: { description_html: description_without_nbsp } }
    result = sanitize_body_hash(attributes, :ticket_body_attributes, :description)

    allow(Helpdesk::HtmlSanitizer).to receive(:clean).and_return(description_without_nbsp)
    allow(Rinku).to receive(:auto_link).and_return(description_without_nbsp)
    allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Test description without nbsp')

    expect(result[:ticket_body_attributes][:description]).to eq('Test description without nbsp')
  end
end
