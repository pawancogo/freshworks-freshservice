module FormBuilders::Redactor

      # !REDACTOR TODO need to keep a default settings options and then later modify based on other editor type
      # If possible move this to a lib settings file

      REDACTOR_SOLUTION_EDITOR = {
        :autoresize => false,
        :tabindex => 2,
        :convertDivs => false,
        :allowTagsInCodeSnippet => true,
        :imageUpload => "/solutions_uploaded_images",
        :clipboardImageUpload => "/solutions_uploaded_images/create_file",
        :imageGetJson => "/solutions_uploaded_images",
        :buttons => ['formatting', 'fontname', 'fontsize', 
          'fontcolor', 'backcolor', 'bold', 'italic', 'underline', 'deleted', '|', 'alignleft', 'aligncenter', 'alignright', 'justify', 
          '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent','|', 'link', 'table', 'image', 'video', 'file', 'codeEditor', 'horizontalrule', '|', 
          'removeFormat', '|', 'html']
      }

      REDACTOR_TICKET_EDITOR = {
        :focus => true,
        :autoresize => false,
        :tabindex => 2,
        :convertDivs => false,
        :allowTagsInCodeSnippet => true,
        :imageUpload => "/tickets_uploaded_images",
        :clipboardImageUpload => "/tickets_uploaded_images/create_file",
        :buttons => ['bold','italic','underline','|','unorderedlist', 'orderedlist',  
                      '|','fontcolor', 'backcolor', '|' ,'link', 'image']
      }

      REDACTOR_TICKET_TEMPLATE_EDITOR = {
        :focus => true,
        :autoresize => false,
        :tabindex => 2,
        :convertDivs => false,
        :allowTagsInCodeSnippet => true,
        :imageUpload => "/ticket_templates_uploaded_images",
        :clipboardImageUpload => "/ticket_templates_uploaded_images/create_file",
        :buttons => ['bold','italic','underline','|','unorderedlist', 'orderedlist',  
                      '|','fontcolor', 'backcolor', '|' ,'link', 'image']
      }

      REDACTOR_DEFAULT_EDITOR = {
        :focus => true,
        :autoresize => false,
        :tabindex => 2,
        :convertDivs => false,
        :setFontSettings => true,
        :buttons => ['bold','italic','underline','|','unorderedlist', 'orderedlist',  
                      '|','fontcolor', 'backcolor', '|' ,'link', 'removeFormat']
      }

      REDACTOR_EMAIL_NOTIFICATION_EDITOR = {
        :autoresize => false,
        :tabindex => 2,
        :convertDivs => false,
        :allowTagsInCodeSnippet => true,
        :imageUpload => "/solutions_uploaded_images",
        :clipboardImageUpload => "/solutions_uploaded_images/create_file",
        :imageGetJson => "/solutions_uploaded_images",
        :buttons => ['formatting', 'fontname', 'fontsize', 
          'fontcolor', 'backcolor', 'bold', 'italic', 'underline', 'deleted', '|', 'alignleft', 'aligncenter', 'alignright', 'justify', 
          '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent','|', 'link', 'table', 'image', 'file', 'codeEditor', 'horizontalrule', '|', 
          'removeFormat', '|', 'html']
      }

      def rich_editor(method, options = {})
        options[:id] = options[:id] || field_id( method, options[:index] )  
        rich_editor_tag(field_name(method), @object.send(method), options).html_safe
      end

      def rich_editor_tag(name, content = nil, options = {})
        id = options[:id] = options[:id] || field_id( name )
        content = options[:value] if options[:value].present?

        redactor_opts = redactor_type options['editor-type']

        _javascript_options = redactor_opts.merge(options).to_json

        # Height set as :height in the redator helper object will be used as the base height for the js editor
        options[:style] = "height:#{options[:height]};" if options[:height]
        options[:rel] = "redactor"
        options[:class] = "redactor-textarea #{options[:class]}" 

        output = []
        output << text_area_tag(name, content, options)

        output << %(<script type="text/javascript">
                      if( !isMobile.any() ){
                        if (window['redactors'] === undefined) window.redactors = {}
                        !function( $ ) {
                          $(function() {
                            var redactorOptions = #{_javascript_options} || {};
                            if (redactorOptions['editor-type'] === 'change'){
                              redactorOptions['keydownCallback'] = onKeyDownCallback;
                              redactorOptions['callback'] = onInitCallback;
                            }

                            window.redactors['#{id}'] = $('##{id}').redactor(redactorOptions)

                            function onKeyDownCallback(redactorObj, event){
                              var key = event.key;
                              if(!event.shiftKey && key==='Tab'){
                                /**
                                  * Currently indent on TAB key press is not supported in our redactor,
                                  * but it still prevents default focus behaviour on TAB press.
                                  * So the below overrides the `preventDefault` method of the event object
                                  * This effectively disables any call to `event.preventDefault()`
                                  * for the Tab key, allowing the default browser behavior to occur.
                                  * This doesn't affect shift+TAB as outdent is still supported in our redactor,
                                  * as it can be used after ordered /unordered lists.
                                  */
                                  event.preventDefault = function(){
                                      //Do nothing
                                      return;
                                  }
                              }
                            }

                            function onInitCallback(redactorObj){
                                jQuery(redactorObj.$editor).attr('aria-label', "#{I18n.t('portal.aria.reply_editor')}");
                            }
                          })  
                        }(window.jQuery);
                      }
                  </script>)

        output.join('')  
      end

      def redactor_type _type
        case _type
          when :solution then
            REDACTOR_SOLUTION_EDITOR
          when :ticket, :change then
            REDACTOR_TICKET_EDITOR
          when :template then
            REDACTOR_TICKET_TEMPLATE_EDITOR
          when :email_notification then
            REDACTOR_EMAIL_NOTIFICATION_EDITOR
          else
            REDACTOR_DEFAULT_EDITOR
        end
      end

end