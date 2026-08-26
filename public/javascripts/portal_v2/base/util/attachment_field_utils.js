var AttachmentFieldUtils = (function() {
  function getFileTypeConfig(feed_json) {
    var acceptedFileTypes = [];
    try {
      acceptedFileTypes = JSON.parse(feed_json.field_options.allowed_file_types || '[]');
    } catch (e) {
      acceptedFileTypes = [];
    }
    var acceptAttr = '';

    if (acceptedFileTypes.length) {
      acceptAttr = acceptedFileTypes.map(function (extension) { return extension.trim() }).join(',');
      acceptedFileTypes = acceptedFileTypes.map(function (type) {
        return type.replace(/^\./, '');
      });
    }

    return {
      acceptedFileTypes: acceptedFileTypes,
      acceptAttr: acceptAttr,
      allowAllFileTypes: !acceptedFileTypes.length
    };
  }

  function buildAttachmentInputWrapper(ctx, feed_json, requiredText, acceptAttr) {
    var attachmentInfoElm = PARTIALS.portal_form_builder_attachment_input({
      fieldId: feed_json.id,
      requiredText: requiredText,
      acceptAttr: acceptAttr,
      editable: ctx.editable,
      iconSrc: '/images/portal_v2/file.svg',
      placeholderKey: 'portal.attachments.attachment_placeholder'
    });

    var element_parent = jQuery('<div />').addClass(ctx.element_parent_class + ' attachment-input ' + requiredText).attr('id', 'attachment-input-' + feed_json.id);
		
		// Add disabled attribute when not editable and no files uploaded
		if (!ctx.editable && (!ctx.field_value || ctx.field_value.length === 0)) {
			element_parent.attr('disabled', true);
		}
		
		element_parent.append(attachmentInfoElm);
		return element_parent;
  }

  function buildAttachmentHintText(ctx, feed_json, acceptedFileTypes) {
		var hintMessage = feed_json.hint || '';
		
		if (acceptedFileTypes.length) {
			var normalizedTypes = acceptedFileTypes.map(function(type) {
				var normalizedType = (type || '').trim().replace(/^\.+/, '');
				return normalizedType ? '.' + normalizedType : '';
			}).filter(function(type) { return type.length; });

			if (normalizedTypes.length) {
				var visibleTypes = normalizedTypes.slice(0, 4);
				var remainingTypes = normalizedTypes.slice(4);
				var remainingCount = remainingTypes.length;

				var baseText = I18n.translate('js_translations.multifile_attachments.supported_files', { formats: visibleTypes.join(', ') });

				if (remainingCount > 0) {
					var tooltipText = remainingTypes.join(', ');
					baseText += ' <span class="attachment-types-pill" tabindex="0" data-tooltip-text="' + ctx.escapeHtml(tooltipText) + '">+' + remainingCount + '</span>';
				}

				hintMessage = baseText;
			}
		}

    return '<label class="attachment-hint-text">' + hintMessage + '</label>';
	}

  function initAttachmentTooltip(parent_div) {
    var pillElement = parent_div.find('.attachment-types-pill');
    if (pillElement.length) {
      FsTooltip({
        targetParent: parent_div[0],
        targetSelector: '.attachment-types-pill',
        tooltipText: pillElement.data('tooltip-text'),
        appendTo: 'body'
      });
    }
  }

  function initAttachmentUpload(ctx, feed_json, fileTypeConfig, submitBtn) {
    var attachmentAPIPath = PORTAL.is_guest_user ? API_URLS.guest_portal.attachments : (API_V2_PATH + '/attachments');

    if (typeof jQuery.fn.attachmentUpload === 'function') {
			jQuery('#attachment-input-' + feed_json.id).attachmentUpload({
				fieldName: ctx.name + '[]',
				config_id: ctx.config_id || ctx.catalog_id || '',
				onAttachmentChange: ctx.custom_field_options && ctx.custom_field_options.onAttachmentChange,
				maxFiles: +feed_json.field_options.max_attachment_limit,
				maxFileSize: 25 * 1024 * 1024, // 25MB
				maxFieldSize: 40 * 1024 * 1024, // 40MB
				acceptedFormats: fileTypeConfig.acceptedFileTypes,
				allowAllFormats: fileTypeConfig.allowAllFileTypes,
				uploadEndpoint: attachmentAPIPath,
				values: ctx.field_value || [],
				editable: ctx.editable,
				deleteInitialValuesFromServer: true,
				submitBtn: submitBtn
			});
		}
  }

  function construct_attachment_field(feed_json, options, val, submitBtn) {
    this.parent_div_class += " " + options.class_name;
    this.set_parent_div(feed_json);
    this.construct_label(feed_json);
    label_ele.attr('for', '');
    label_parent.append(label_ele);
    parent_div.append(label_parent);

    var requiredText = this.required ? 'required' : '';
    var fileTypeConfig = getFileTypeConfig(feed_json);

    var element_parent = buildAttachmentInputWrapper(this, feed_json, requiredText, fileTypeConfig.acceptAttr);
    var hintText = buildAttachmentHintText(this, feed_json, fileTypeConfig.acceptedFileTypes);

    parent_div.append(element_parent);
    parent_div.append(hintText);
    parent_div.appendTo(this.container);

    initAttachmentTooltip(parent_div);
    initAttachmentUpload(this, feed_json, fileTypeConfig, submitBtn);
    attachListenersForAttachmentInput(parent_div);
  }

  function attachListenersForAttachmentInput(parent_div) {
    // Open the native file picker on Enter/Space; the real file input is hidden,
    // so we forward to the sibling `input.attachment-input`.
    parent_div.off('keydown.attachFieldLivechange', '.link-btn').on('keydown.attachFieldLivechange', '.link-btn', function (event) {
      if (event.keyCode === KEYS.ENTER || event.keyCode === KEYS.SPACE) {
        event.preventDefault();
        $(this).siblings('input.attachment-input').trigger('click');
      }
    });
  }

  return {
    construct_attachment_field: construct_attachment_field
  };
})();