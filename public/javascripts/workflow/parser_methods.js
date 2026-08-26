var PARSER_TABLE = (function($){
    var methods = {};

    // Used to create and append table / rows
    methods.render = function(params){
        var data = {
            add_new_row: params.add_new_row || false,
            row_data: params.row_data || false,
            insert_table: params.insert_table || false,
            is_output: params.is_output || false
        };
        return JST['workflow/templates/parser_table'](data);
    }

    // Core logic to iterate JSON payload
    methods.JSONLoop = function(obj, root_key, is_output, is_array, loop_count){
        var rows = '',
            is_loop,
            data_type,
            loop_count = loop_count || 1,
            table_params = {},
            isValidJSON = true;

        // Helper function to handle child rows validation
        function appendChildRows(childRows) {
            if(childRows) {
                rows += childRows;
            } else {
                isValidJSON = false;
            }
            return childRows;
        }

        var keys = Object.keys(obj);
        for (var index = 0; index < keys.length; index++) {
            var key = keys[index];
            var value = obj[key];
            data_type = value && WF_UTILS.getDataType(value);
            if(is_output && WF_UTILS.getDataType(obj) === 'array' && (data_type === 'object' || data_type === 'array') && loop_count === 1) {
                // skipping the iterarion for output in case of array input
                if(!appendChildRows(PARSER_TABLE.JSONLoop(value, root_key, is_output, is_array))) break;
                continue;
            }
            if(typeof key === "string"){
                key = key.replace(/\./g, "");
                if(PARSER_TABLE.checkMaliciousContent && WorkflowUtils.isMalicious(key)) {
                    isValidJSON = false;
                    break;
                }
            }
            is_loop = (data_type == 'object' && Object.keys(value).length) || (data_type == 'array' && value.length);
            table_params = {
                id: output_counter++,
                key: key,
                value: value,
                rows: rows,
                root_key: root_key,
                is_array: is_array,
                loop_count: loop_count,
                is_output: is_output
            }
          
            if(is_loop){
                if(is_output && data_type == 'array'){ // for output schema
                    table_params.type = PARSER_TABLE.getCollectionName(value);
                    value = value[0];
                }

                table_params.has_child = true;
                rows += PARSER_TABLE.constructRow(table_params);

                if(is_output && data_type == 'array'){ // for output schema
                    loop_count++;
                    table_params.loop_count = loop_count;
                    table_params.id = output_counter++,
                    table_params.type = WF_UTILS.getDataType(value);
                    table_params.key = key + '_' + table_params.type;
                    table_params.array_key = key;
                    table_params.value = value;
                    table_params.has_child = (table_params.type == 'object' || table_params.type == 'array');
                    rows += PARSER_TABLE.constructRow(table_params);

                    if(table_params.type == 'string' || table_params.type == 'number'){
                        loop_count--;
                        continue;
                    }
                }

                loop_count++;
                table_params.loop_count = loop_count;
                var path_expression = PARSER_TABLE.constructPath({
                    is_output: is_output,
                    is_array: is_array,
                    root_key: root_key,
                    key: key
                });

                if(!appendChildRows(PARSER_TABLE.JSONLoop(value, path_expression, is_output, data_type == 'array', loop_count))) break;
                loop_count--;
                
                if(is_output && data_type == 'array' && table_params.type == 'object'){
                    loop_count--;
                }
            }
            else
                rows += PARSER_TABLE.constructRow(table_params);
        }

        return isValidJSON ? rows : '';
    }

    // Construct single row with data
    methods.constructRow = function(table_row){
        var path_expression = PARSER_TABLE.constructPath(table_row);
            row_data = {
            id: table_row.id,
            key: table_row.key,
            value: table_row.value,
            type: table_row.type || false,
            path_expression: path_expression,
            indent_value: table_row.loop_count,
            toggle_icon: PARSER_TABLE.toggleIcon(table_row.has_child, table_row.loop_count)
        };

        
        // To set data type based on resolved path expression
        var resolved_value = PARSER_TABLE.getJSONPathValue(path_expression, table_row.is_output),
            data_type =  WF_UTILS.getDataType(resolved_value);
        row_data.type = (resolved_value && data_type === 'array') ? PARSER_TABLE.getCollectionName(resolved_value) : data_type;
        
        return PARSER_TABLE.render({row_data: row_data, is_output: table_row.is_output});
    }

    // JSON path expression for sample table row
    methods.constructPath = function(table_row){
        if(table_row.is_array){
            if(table_row.is_output)
                return table_row.root_key+'[*].'+table_row.key;
            else
                return table_row.root_key+'['+table_row.key+']';
        }
        else if(table_row.is_output && table_row.array_key){ // for output schema
            return table_row.root_key+'.'+table_row.array_key+'[*]';
        }
        else if(table_row.loop_count == 0 && table_row.root_key === '$')
            return table_row.root_key;
        else
            return table_row.root_key+'.'+table_row.key;
    }

    methods.toggleIcon = function(has_child, loop_count){
        var toggle_icon_class = has_child ? 'class="toggle-table-rows ficon-arrow-down"' : '';
        return '<span style="margin-left:'+(loop_count || 0)*20+'px" '+toggle_icon_class+'></span>';
    }

    // Get table rows from JSON payload
    methods.getAllRowsFromJSON = function(input_json, is_output, is_add, output_counter){
        if(input_json && input_json.trim() && WF_UTILS.isValidJSON(input_json) || is_add){
            var input_json_parsed = JSON.parse(input_json);
            var root_row = PARSER_TABLE.constructRow({
                id: output_counter++,
                key: 'root',
                value: (is_add ? {} : input_json_parsed),
                root_key: '$',
                is_array: false,
                loop_count: 0,
                indent_value: 0,
                has_child: true,
                is_output: is_output
            });

            if(is_add) return root_row;

            var child_rows = PARSER_TABLE.JSONLoop(input_json_parsed, '$', is_output, _.isArray(input_json_parsed));
            if (child_rows) return root_row + child_rows;
        }
        return false;
    }

    // Add new output with Root row and a new empty row
    methods.addNewOutputTable = function(output_table){
        output_table.find('tbody').append(PARSER_TABLE.getAllRowsFromJSON(false, true, true));
        output_table.find('tbody').find('a[data-action="add"]').trigger('click');
        output_table.find('tbody tr').eq(0).addClass('root-row').attr({ 'id': output_counter++, 'data-pattern': 0 });
        output_table.find('select:last-child').select2({minimumResultsForSearch: -1});
    }

    // Get Output table data to send it to backend
    methods.getOutputData = function(){
        var output = [];
        jQuery('#output_json_table tbody > tr').each(function(index){
            var elm = jQuery(this),
                name_cell = elm.find('td').eq(0).find('.cell-text'),
                level =  parseInt(name_cell.find('> span').css('margin-left'))/20, // indent/space
                row = { 'n': name_cell.text().trim(), 
                        't': WORKFLOW_CONSTANTS.PARSER_DATA_TYPES.indexOf(elm.find('td').eq(1).find('select').attr('data-value')),
                        'p': elm.find('td').eq(2).find('.cell-text').text().trim(),
                        'id': parseInt(elm.attr('id')),
                        'c': []
                      };
            // n - label,  t- type, p- path expression, c - child

            if(level == 0){
                output.push(row);
            }
            else{
                var child_objects = output;
                for(var i = 0; i < level; i++){ // traverse the leaf child based on depth
                    child_objects = child_objects.last().c;
                }
                child_objects.push(row);
            }
        });
        return output;
    }

    // To Evaluate JSON path expression for preview column
    methods.getJSONPathValue = function(expr, is_output){
        
        var path_value = PARSER_TABLE.json_input && WF_UTILS.isValidJSON(PARSER_TABLE.json_input) && jsonPath(JSON.parse(PARSER_TABLE.json_input), expr);
        if(path_value){
          var path_result = PARSER_TABLE.isFilterPattern(expr) ? path_value : path_value[0];
        }
        return (path_value === false || path_value === undefined || path_value === '') ? '' : path_result;
    }
    
    methods.isFilterPattern = function(path){
      return path.match(/\$.*\.\*.*/)|| path.match(/\$.*\[(([^0-9'"]+)|([0-9]*[^0-9'"]+[0-9]*)).*\].*/);   
    }

    methods.getCollectionName = function(value){
        var type = WF_UTILS.getDataType(value);

        // To display array of items "Type"
        if(type == 'object'){
            return type;
        }
        else if(type == 'array'){
            type = WF_UTILS.getDataType(value[0]);
            if(type == 'object' || type == 'string' || type == 'number' || type == 'boolean'){
                return 'arrayof'+type+'s'; // ex: arrayofstrings
            }
        }
        else
            return type;
    }

    // Used to reposition row actions button
    methods.attachScroll = function(wrapper, row_count, adjust_buttons){
        var row_limit = 60,
            processed_rows = row_count || 60,
            table = wrapper.find('table'),
            table_btns = table.find('.btn-group'),
            visible_rows = 0,
            pos = 0,
            rows;
        
        wrapper.off('scroll').on('scroll', _.debounce(function(){
            visible_rows = wrapper.scrollTop() / 30; // 30 = min height of a table row

            // apply readmore plugin to new rows before getting visible in viewport
            if(visible_rows > (processed_rows - row_limit)){
                rows = table.find('tbody tr:nth-child(n+'+processed_rows+'):nth-child(-n+'+(processed_rows+row_limit)+') .path-content:not([data-readmore])');
                if(rows.length){
                    PARSER_TABLE.readMoreContent(rows);
                    processed_rows += row_limit;
                }
            }
            // incase of toggle, scroll value is lesser than processed rows
            else if(row_count >= processed_rows){
                rows = table.find('tbody tr:nth-child(n+'+row_count+'):nth-child(-n+'+(row_count+row_limit)+') .path-content:not([data-readmore])');
                if(rows.length){
                    PARSER_TABLE.readMoreContent(rows);
                    row_count += row_limit;
                    processed_rows += row_limit;
                }
            }

            // position "more" menu in viewport, when horizontal scroll appears
            if(adjust_buttons){
                pos = table.width() - wrapper.width() - wrapper.scrollLeft() + 10;
                table_btns.css('right', pos);
            }
        }, 200));
        wrapper.trigger('scroll');
    }

    // Readmore
    methods.readMoreContent = function(elmList){
        elmList.each(function(){
            var elm = $(this),
                type = elm.attr('data-value-type'),
                elm_height = 60,
                view_text = I18n.t('js_translations.readmore.view_more');

            if(type && _.include(WORKFLOW_CONSTANTS.PARSER_COLLECTION_TYPES, type)){
                elm_height = 0;
                view_text = I18n.t('js_translations.workflow_parser.json_table.view') + ' ' + I18n.t('js_translations.workflow_parser.json_table.type_list.'+type); // View Array of Objects
            }

            if(this.offsetHeight > 60){
                var readmoreSelector = 'tr[id="'+elm.closest('tr').attr('id')+'"] .path-content'; // ex: tr[id="2"] .path-content
                elm.readmore({
                    selector: readmoreSelector,
                    collapsedHeight: elm_height, 
                    moreLink: '<a href="#">'+view_text+'</a>', 
                    lessLink: '<a href="#">'+I18n.t('js_translations.readmore.hide')+'</a>' 
                });
            }
        });
    }
  
    return methods;
})(jQuery);
