
/**
 * MODULE : TABLE VIEW
 * 
 * @author: Aseem Aishwarya <aseem.aishwarya@freshworks.com>
 */

(function ($) {
    "use strict";

    /**
     * Class: TableView
     * This Class can be used to create customizable dataTable component.
     * 
     * @param {*} options 
     *      containerSelector   (String)    Selector for the table rendering container
     *      module:             (String)    Unique Identifier for the table. Will be appended in the parent class.
     *      columnsCustomizable:(Boolean)   To enable column customization  
     *      checkBoxEnabled:    (Boolean)   To enable checkboxes for each row
     *      checkboxAttribute:  (String)    To add custom attributes to checkbox for checkboxEnabled table
     *      emptyTableText      (String)    Text to be shown when there are no records in the table
     *      drawCallback:       (Function)  Callback function to be executed after every draw of the dataTable
     *      rowCallback:        (Function)  Callback function to be executed after row render
     *      colUpdateAPI        (String)    Update URL for Column Customization Save
     *      colUpdateCallback   (Function)  Callback function after successful save of column customizations
     *      defaultColWidth:    (String)    Default width for all the columns in DataTable. Default is 100px;
     *      customColWidths:    (Object)    Specify column widths for selected columns
     *      groupedColumns:     (Object)    Group multiple data into single column
     *      colStorageObjName:  (String)    Key Name for localStroage key to save column widths. Ignore if width save not required
     *      columnDataFormat:   (Object)    Defines the format in which data should be rendered for any specified column
     *      selectedWorkspace:  (String)    Selected Workspace values for table view.
    */
    window.TableView = function (options) {
        
        this.RTL = $("html").attr("dir") === "rtl";
        this.containerSelector = options.containerSelector;
        this.module = options.module;
        this.columnsCustomizable = options.columnsCustomizable || false;
        this.customizeBtnLabel = options.customizeBtnLabel || false;

        //Customizing Table Properties
        this.checkBoxModel = options.checkBoxEnabled;
        this.checkboxAttribute = options.checkboxAttribute || "" ;
        this.emptyTableText = options.emptyTableText || I18n.t("js_translations.ticket_table_ui.empty_state");
        this.sortableTable = options.sortableTable;
        this.sortableData = options.sortableData || "";

        //Callbacks
        if (typeof options.drawCallback == "function") {
            this.drawCallback = options.drawCallback;
        }
        if(typeof options.rowCallback == "function"){
            this.rowCallback = options.rowCallback;
        }
        this.colUpdateAPI = options.colUpdateAPI;
        this.colUpdateCallback = options.colUpdateCallback;

        //Customizing Column Properties
        this.DEFAULT_COLUMN_WIDTH = options.defaultColWidth ||  "100px";
        this.CUSTOM_COLUMN_WIDTHS = options.customColWidths || {};
        this.GROUPED_COLUMNS = options.groupedColumns || {};
        this.COL_STORAGE_NAME = options.colStorageObjName;

        //Customizing Data Properties
        this.columnDataFormat = options.columnDataFormat || {};

        // Custom Multiselect Dropdown type
        this.multiSelectOpts = {
            columnWidth: "260px",       // Width of the multiselect column in table
            columnClass: "multiselect-header ",
            fieldType: ["custom_multi_select_dropdown", "custom_multi_lookup"]
        };

        this.data = [];
        this.COLUMNS = [];
        this.colLimit = 20;
        this.columnsFixed = options.checkBoxEnabled ? 1 : 0;
        this.col_width_obj = JSON.parse(localStorage.getItem(this.COL_STORAGE_NAME)) || {};// Saves the current column width of columns
        this.selectedWorkspace = options.selectedWorkspace || '' ;
        return this;
    };
    TableView.prototype = {

        constructor: TableView,

        //default format for checkbox type columns
        checkboxColumnDataFormat :  function(aaData, name){
            var renderer =name ? I18n.t("js_translations.ticket_table_ui.true") : I18n.t("js_translations.ticket_table_ui.false");
            return "<span>"+renderer+"</span>";
        },
        //default format for date type columns
        dateColumnDataFormat : function(aaData, name){
            var renderer = name ? ItilUtil.getDateTime(name,"filter_format", false, true) : "-";
            return "<span>"+renderer+"</span>";
        },
        dateTimeColumnDataFormat: function(aaData, name){
            var renderer = name ? ItilUtil.getDateTime(name,"filter_format", true , true) : "-";
            return "<span>"+renderer+"</span>";
        },
        multiSelectColumnDataFormat: function(aaData, name) {
            var renderer = name, 
                result = '', 
                limit = 2;  // Number of multiselect options to be displayed in the column
            $.each(renderer, function(key, val) {
                if(val) {
                    if(key < limit) {
                        result += "<span class='ellipsis multiselect-pill tooltip' data-original-title='"+ val +"'>"+val+"</span>" 
                    } else if(key === limit) {
                        var final = '', menuList = '';
                        var parent = '<div class="dropdown more-options-multiselect-tab"><a class="pull-right more-options-dropdown" data-toggle="dropdown">+' + I18n.t('js_translations.ticket_table_ui.more', { count: renderer.length - 2 }) + '</a><ul class="dropdown-menu multiselect_dropdown hide" role="menu">';
                        for(var i = limit; i < renderer.length; i++) {
                            menuList += '<li>'+ renderer[i] +'</li>'
                        }
                        result += parent + menuList + '</ul></div>';
                    }
                }
            });
            return result;
        },
        //default format for all other columns
        defaultColumnDataFormat :  function(aaData, name){
            var renderer = name ? name : "-";
            return "<span>"+renderer+"</span>";
        },
        //updates the dataStore for the dataTable
        setData: function(data){
            data = data||{};
            this.data = data;
        },
        //fetches data from dataStore
        getData: function(){
            return this.data;
        },
        //check for data presence in dataStore
        hasData: function(){
            return this.data.length;
        },
        //updates the column definition for dataTable
        setColumns: function(columns){
            this.CUSTOMIZE_COLUMNS = columns; // Creating object to create column customizers

            var columnArray = [];
            var len = columns.length
            for(var i=0; i<len; i++){
                var column = columns[i];
                if(column.selected && column.label){
                    columnArray.push(column);
                }
                if(column.nested){
                    for(var j=0; j<column.nested.length; j++){
                        if(column.nested[j].selected && column.nested[j].label){
                            columnArray.push(column.nested[j]);
                        }
                    }
                }
            }
            if (this.checkBoxModel) {
                var checkBoxObj = { "position": 0, "name": "check", "label": "", "selected": true, "hidden": true };
                columnArray.unshift(checkBoxObj);
            }
            this.COLUMNS = columnArray;
        },
        
        renderTableView: function(){
            var tableViewOpts = {
                "table_class": this.module,
                "checkbox_enabled": this.checkBoxModel,
                "columns_customizable": this.columnsCustomizable,
                "customize_btn_label": this.customizeBtnLabel,
                "is_modern_ui": window.mode === "modern-ui"
            }
            jQuery(this.containerSelector).html(HBSUtils.getTemplate('table_view/table_view')(tableViewOpts));
            $LAB.script(LAB_URL_LIST.data_table).wait().script(LAB_URL_LIST.data_table_plugins).wait(jQuery.proxy(function(){
                this.createColumnDef().attachEvents();
                if(this.columnsCustomizable){
                    this.renderColumnCustomizer();
                }
            },this));
        },
        //creates the column Definition Array for the dataTable
        createColumnDef: function(){
            var columnDef = [];
            var column;
            var groups = [];
            this.columnsFixed = this.checkBoxModel ? 1 : 0;
            for (var i = 0; i < this.COLUMNS.length; i++) {
                var columnObj = this.COLUMNS[i];
                column = {};
                var currentGroup = this.GROUPED_COLUMNS[columnObj.name];
                if (!columnObj.selected || groups.indexOf(currentGroup) > -1) {
                    continue;
                }
                if (currentGroup) {
                    column.sName = column.mData = currentGroup;
                    groups.push(this.GROUPED_COLUMNS[columnObj.name])
                } else {
                    column.sName = column.mData = columnObj.name;
                }
                column.aTargets = columnObj.position;
                column.bSortable = columnObj.sortable || false;
                column.sClass = "ellipsis " + column.mData;
                column.sTitle = "<span class='table_view_header' data-name='"+column.mData+"'>"+columnObj.label+"</span>";
                column.sWidth = this.CUSTOM_COLUMN_WIDTHS[columnObj.name] ? this.CUSTOM_COLUMN_WIDTHS[columnObj.name] : this.DEFAULT_COLUMN_WIDTH;
                if(this.col_width_obj && this.col_width_obj[column.mData]){
                    column.sWidth = this.col_width_obj[column.mData];
                }
                if(_.include(this.multiSelectOpts.fieldType, columnObj.field_type)) {
                    column.sClass = this.multiSelectOpts['columnClass'] + column.mData;
                    column.sWidth = this.multiSelectOpts['columnWidth'];
                }
                if(columnObj.frozen){
                    this.columnsFixed++;
                }
                column.fnRender = this.columnDataFormat[column.sName] ? this.columnDataFormat[column.sName] : this.defaultColumnDataFormat;
                if(columnObj.field_type && typeof this.columnDataFormat[columnObj.sName] !="function"){
                    if(_.include(["custom_date"], columnObj.field_type) && columnObj.date_only){
                        column.fnRender = this.dateColumnDataFormat;
                    }else if(_.include(["custom_date"], columnObj.field_type)){
                        column.fnRender = this.dateTimeColumnDataFormat;
                    }else if(_.include(["custom_checkbox"], columnObj.field_type)){
                        column.fnRender = this.checkboxColumnDataFormat;
                    }else if(_.include(["custom_multi_select_dropdown", "custom_multi_lookup"], columnObj.field_type)) {
                        column.fnRender = this.multiSelectColumnDataFormat;
                    }
                }
                if (this.checkBoxModel && column.sName == "check") {
                    column.fnRender = $.proxy(function (aaData, name) {
                        var colCheckBox= "<span><input type='checkbox' {0} class='selector' value='{1}'/><label></label></span>";
                        return ItilUtil.format(colCheckBox,[this.checkboxAttribute,aaData.aData.display_id]);
                    }, this);
                    column.sClass = "check";
                }
                columnDef.push(column);
            }
            this.COLUMNS_DEF = columnDef;
            this.renderDataTable();
            return this;
        },
        // render Datatable with the column definition and dataStore 
        // Pagination not implemented as of now
        renderDataTable: function(restrictFixedCols){
            this.dataTableInited = true;
            if(this.oTable) {
                this.oTable = null;
                $("#table-list").empty()
            }
            this.oTable = $("#table-list").DataTable({
                responsive: true,
                "sDom": '<"tbl-ctrls clearfix"<"custom_buttons floatl">Rrt>',
                "bDeferRender": true,
                "oLanguage": {
                     "sSearch": "",
                     "sEmptyTable": this.emptyTableText
                },
                "oColReorder": {
                    "fnColResizeCallback": $.proxy(function(ele){
                        if(this.COL_STORAGE_NAME){
                            var colName = jQuery(ele).find(".table_view_header").data("name");
                            var width = jQuery(ele).width();
                            this.col_width_obj[colName] = width;
                            localStorage.setItem(this.COL_STORAGE_NAME, ItilUtil.protoJSONStringify(this.col_width_obj));
                            for(var i=0; i<this.COLUMNS_DEF.length; i++){
                                if(this.COLUMNS_DEF[i].sName == colName){
                                    this.COLUMNS_DEF[i].sWidth = width;
                                    return false;
                                }
                            }
                        }
                    },this)
                },
                "fixedHeader": true,
                "aoColumns": this.COLUMNS_DEF,
                "bPaginate": false,
                "bSort": this.sortableTable,
                "aaSorting": this.sortableData,
                "sScrollX": "100%",
                "bProcessing": false,
                "bScrollCollapse": false,
                "iDisplayLength": 30,
                "multipleSelection": true,
                "aaData": this.data,
                "fnCreatedRow": $.proxy(function( row, data, dataIndex ) {
                    $(row).attr('data-row', dataIndex);
                    this.rowCallback(row,data);
                },this),
                "fnDrawCallback": $.proxy(function(){
                    if(this.dataTableInited){
                        this.drawCallback();
                        this.dataTableInited = false;
                    }
                }, this)
            });
            this.skipFixedCol = this.checkBoxModel && !this.data.length;
            var $tableHeader = $(".dataTables_scrollHeadInner");
            var lastColPos = this.RTL? $tableHeader.find("th:last-child").position().left :  $tableHeader.find("th:last-child").position().left + $tableHeader.find("th:last-child").width();
            var needFixedCols = Math.abs(lastColPos - $tableHeader.width())>25;
            if (this.columnsFixed && this.data.length && !restrictFixedCols && needFixedCols) {
                this.fixColAPI = new jQuery.fn.dataTable.FixedColumns(this.oTable, {
                    "iLeftColumns": this.columnsFixed,
                    "sLeftWidth": "relative"
                });
                this.customizeFixedColEvents();
            }
        },
        fixColumns: function(){
            this.fixColAPI.s.iLeftColumns = this.columnsFixed;
            this.fixColAPI.fnRedrawLayout();
            $(".DTFC_LeftWrapper th, .DTFC_RightWrapper th").off('.ColReorder');
            var fixedColumnsArr=[];
            this.COLUMNS_DEF.each($.proxy(function(obj, idx) {
                if(idx<this.columnsFixed && obj.sName != "check"){
                    fixedColumnsArr.push(obj.sName);
                }
            },this));
            var payload = {frozen_columns: fixedColumnsArr};
            privateApiAjax({
                url: this.colUpdateAPI,
                type:"PATCH",
                contentType: "application/json",
                data: ItilUtil.protoJSONStringify(payload),
                success: function(){
                   
                }
            });
        },
        customizeFixedColEvents:  function(){
            var dragging = false,//Current State of dragging fixed columns
                _this = this,
                movableCol = false,
                fixedBoundaryPos = _this.RTL ? $(".DTFC_LeftBodyWrapper").offset().left : $(".DTFC_LeftBodyWrapper").offset().left + $(".DTFC_LeftBodyWrapper").width(),
                tableBoundary = $(".dataTables_scroll").offset().left + $(".dataTables_scroll").width(),
                tableContainer = $("#table-list-view"),
                tableOffset = tableContainer.offset(),
                currPosition = 0,
                $tooltip = tableContainer.find("#fix_cols_tooltip"),
                $scroller = tableContainer.find("#col_scroller"),
                $body = $("body");
            
            $(".DTFC_LeftWrapper th, .DTFC_RightWrapper th").off('.ColReorder');
            tableContainer.off(".fixCols");
            tableContainer.on( 'mousedown.fixCols', ".DTFC_LeftWrapper td, .DTFC_LeftWrapper th, .DTFC_RightWrapper td, .DTFC_RightWrapper th", function (e) {
                e.preventDefault();
                fixedBoundaryPos = _this.RTL ? $(".DTFC_LeftBodyWrapper").offset().left : $(".DTFC_LeftBodyWrapper").offset().left + $(".DTFC_LeftBodyWrapper").width();
                if(!dragging && Math.abs(e.pageX - fixedBoundaryPos) <= 10){
                    dragging = true;
                    $(this).removeClass("fixColIndicator");
                    $body.addClass("dragging-enabled");
                    $tooltip.addClass("hide");
                    tableContainer.find(".ticket-description-tip, .tooltip, [rel='contact-hover'], .quick-action, .group-agent-parent").addClass("disabled");
                    $(".twipsy, .qtip").hide();
                    if( tableContainer.find(".check input[type='checkbox']:checked").length > 0){
                        tableContainer.find(".check input[type='checkbox']").prop("checked", false).trigger("change");
                    }
                }
            });
            tableContainer.on('mousemove.fixCols', "td, th", function(e){
                var $this = $(this);
                currPosition = e.pageX;
                var isRight = $this.closest(".dataTables_scroll").length > 0;
                var parent = isRight ? $this.closest(".dataTables_scroll") : $this.closest(".DTFC_LeftWrapper");
                if(e.which && dragging){
                    e.preventDefault();
                    $scroller.css({left:currPosition -tableOffset.left - 5}).removeClass("hide");
                    if(!$this.hasClass("border-left") && !$this.hasClass("border-right")){
                        $(".border-right, .border-left").removeClass("border-right border-left");
                    }
                    var relX = currPosition - $this.offset().left;//Cursor Position in the cell
                    var width = $this.width();
                    var cellClass = relX < width/2 ? "border-left" : "border-right";
                    if(_this.RTL){
                        cellClass = relX < width/2 ? "border-right" : "border-left";
                    }
                    var index = $this.index();
                    if(!$this.hasClass(cellClass)){
                        parent.find("tr td:nth-child("+(index+1)+"), tr th:nth-child("+(index+1)+")").removeClass("border-right border-left").addClass(cellClass);
                    }
                    if(tableBoundary - currPosition < 10){
                        clearFreezeCol();
                    }
                }else{
                    var hoverClass = $this.closest(".DTFC_LeftWrapper,.DTFC_RightWrapper").length>0 && Math.abs(currPosition - fixedBoundaryPos) <= 10;
                    if(hoverClass){//If the cursor is in draggable area
                        tableContainer.find(".fixColIndicator").removeClass("fixColIndicator");
                        $this.addClass("fixColIndicator");
                        var tipLeftPos = _this.RTL ? currPosition - tableOffset.left -  $tooltip.width() - 10 : currPosition - tableOffset.left + 10;
                        $tooltip.removeClass("hide").css({top: e.pageY - tableOffset.top + 10, left: tipLeftPos});
                        movableCol = true;
                    }else if(movableCol){
                        $tooltip.addClass("hide");
                        tableContainer.find(".fixColIndicator").removeClass("fixColIndicator");
                        movableCol = false;
                    }
                }
                    
            });
            tableContainer.on( 'mouseup.fixCols', "td, th", function (e) {
                if(dragging){
                    dragging = false;
                    e.preventDefault();
                    var $this = $(this);
                    var addCurrentCell = $this.hasClass("border-right") ? 1 : 0;
                    _this.columnsFixed = ($this.index()+addCurrentCell);
                    
                    _this.fixColumns();
                    clearFreezeCol();
                    var fixedCols =  _this.columnsFixed -1 ;
                    var groups = [];
                    for(var i=0; i<_this.CUSTOMIZE_COLUMNS.length; i++){
                        var columnObj = _this.CUSTOMIZE_COLUMNS[i];
                        var currentGroup = _this.GROUPED_COLUMNS[columnObj.name];
                        if(currentGroup && groups.indexOf(currentGroup) > -1){
                            continue;
                        }
                        if(columnObj.selected){
                            _this.CUSTOMIZE_COLUMNS[i].frozen = fixedCols > 0;
                            fixedCols--;
                        }
                        groups.push(currentGroup);
                        if(columnObj.nested){
                            for(var j=0; j<columnObj.nested.length; j++){
                                if(columnObj.nested[j].selected){
                                    _this.CUSTOMIZE_COLUMNS[i].nested[j].frozen = fixedCols  > 0;
                                    fixedCols--;
                                }
                            }
                        }
                    }
                   _this.renderColumnCustomizer();
                   fixedBoundaryPos = _this.RTL ? $(".DTFC_LeftBodyWrapper").offset().left : $(".DTFC_LeftBodyWrapper").offset().left + $(".DTFC_LeftBodyWrapper").width();
                   $(".twipsy, .qtip").hide();
                }
            });
            tableContainer.on( 'mouseup.fixCols', "#col_scroller", function(e){
                var positionX = e.pageX + 10 , positionY = e.pageY;
                var ele = document.elementFromPoint(positionX,positionY);
                if($(ele).attr("id")!="col_scroller"){
                    $(ele).trigger("mouseup");
                }else{
                    clearFreezeCol();
                }
            });
            tableContainer.on("mouseleave", function(){
                if(dragging){
                    dragging = false;
                    clearFreezeCol();
                } 
                $tooltip.addClass("hide"); 
            });
            function clearFreezeCol(){
                $body.removeClass("dragging-enabled");
                $("#table-list-view td, th").removeClass("border-right border-left fixColIndicator");  
                $scroller.css({left:0}).addClass("hide");
                $tooltip.addClass("hide"); 
                tableContainer.find(".ticket-description-tip, .tooltip, [rel='contact-hover'], .quick-action, .group-agent-parent").removeClass("disabled"); 
                tableContainer.find(".group-agent-parent,.quick-action").removeClass("selected");            
            }
        },   
        //update the dataStore for DataTable and redraws the dataTable
        updateDataTable: function (data) {
            if (data) {
                this.data = data;
            }
            if(!this.oTable){
                this.renderTableView();
                return false;
            }
            this.oTable.fnClearTable();
            this.oTable.fnAddData(this.data, false);
            this.dataTableInited = true;
            this.oTable.fnDraw();
            if(this.skipFixedCol && this.data.length){
                this.skipFixedCol = false;
                this.fixColAPI = new jQuery.fn.dataTable.FixedColumns(this.oTable, {
                    "iLeftColumns": this.columnsFixed,
                    "sLeftWidth": "relative"
                });
            }
        },
        //render the Column Customizer 
        renderColumnCustomizer: function(){
            var custom_column_items = "";
            this.columnCustomizerEle = $("#column_customization_options");
            var $customizableColumns =  this.columnCustomizerEle.find("#customizable_columns").empty();
            var customColumns = this.CUSTOMIZE_COLUMNS.filter(function(column){return !column.hidden && column.label;});
            var groups = [];
            $.each(customColumns, $.proxy(function (idx, obj) {
                var currentGroup = this.GROUPED_COLUMNS[obj.name];
                if(currentGroup && groups.indexOf(currentGroup) > -1){
                    return; // Exclude duplicate columns for grouped data
                }
                groups.push(currentGroup);
                custom_column_items += HBSUtils.getTemplate('table_view/table_view_col')({obj:obj});
                
            },this));
            $customizableColumns.append(custom_column_items);
            $("#table-list-view").on("click.table_view", "#column_customization_options", function (e) { e.stopPropagation(); });
            var o_p = 0, ss_top = 0, ss_height = 0, ss_sheight = 0;
            $customizableColumns.disableSelection().sortable({
                placeholder: "ui-state-highlight",
                containment: 'parent',
                scroll: true,
                tolerance: "pointer",
                items: "div.line-item:not(.disabled)",
                sort: $.proxy(function(event, ui) {
                    var $wrapper = this.columnCustomizerEle.find(".list_wrapper");
                    ss_top = $wrapper.scrollTop();
                    ss_height = $wrapper.height();
                    ss_sheight = $wrapper[0].scrollHeight;
                    if (o_p < ui.position.top && ss_sheight >= ss_top + ss_height){
                        $wrapper.scrollTop(ss_top + 2);
                    }else if (o_p > ui.position.top && ss_top > 0){
                        $wrapper.scrollTop(ss_top - 2);
                    }
                    o_p = ui.position.top;
                },this),
                stop: function(event, ui){
                    var $item = $(ui.item);
                    var lastFrozen = $customizableColumns.find(".frozen:last");
                    var frozenIndex = lastFrozen.hasClass("child-line-item") ? lastFrozen.closest(".line-item").index() : lastFrozen.index();
                    var currentIndex = $item.index();
                    $item.toggleClass("frozen", $item.children(".vis_col").length>0 && currentIndex<frozenIndex);
                    $item.find(".child-line-item").each(function(idx, item){
                        $(item).toggleClass("frozen", $(item).children(".vis_col").length>0 && currentIndex<frozenIndex);
                    });
                }
            });
            var $checkBoxes = this.columnCustomizerEle.find("input[type='checkbox']");
            var colLimit = $checkBoxes.filter(":checked").length >= this.colLimit;
            $checkBoxes.filter(":not(:checked)").prop("disabled", colLimit);
        },
        toggleTableClass: function(ele, className, toggle){
            var rowEle = ele.is("tr") ? ele : ele.closest("tr");
            var rowIdx = rowEle.index();
            var draggingEnabled = $("body").hasClass("dragging-enabled");
            var row = $("#table-list-view").find(".dataTables_scrollBody tbody tr:eq(" + rowIdx + "),.DTFC_LeftBodyWrapper tbody tr:eq(" + rowIdx + "),.DTFC_RightBodyWrapper tbody tr:eq(" + rowIdx + ")");
            row.toggleClass(className,toggle && !draggingEnabled);
        },
        attachEvents: function(){
            var tableContainer = $("#table-list-view");
            tableContainer.on("change.table_view", ".DTFC_Cloned tbody td.check .selector", function () {
                var checked = $(this).prop('checked');
                var rowEle = $(this).closest('tr');
                rowEle.toggleClass("active", checked);
                $("#table-list tbody tr").eq(rowEle.attr("data-row")).toggleClass("active", checked);
            });
            tableContainer.on("mouseover.table_view", ".dataTables_scrollBody tbody tr,.DTFC_LeftBodyWrapper tbody tr,.DTFC_RightBodyWrapper tbody tr", $.proxy(function(e) {
                this.toggleTableClass($(e.target),"hovered", true);
            },this));
            tableContainer.on("mouseout.table_view", ".dataTables_scrollBody tbody tr,.DTFC_LeftBodyWrapper tbody tr,.DTFC_RightBodyWrapper tbody tr", $.proxy(function(e) {
                this.toggleTableClass($(e.target),"hovered", false);
            },this));
            tableContainer.on("click.table_view","#column_customization .customize_btn, .cust_btn",function(){
                tableContainer.find("#column_customization_search_text").val("").trigger("keyup");
            });
            tableContainer.on("click.table_view","#column_customization #cancel_reorder",$.proxy(function(){
                this.renderColumnCustomizer();
                tableContainer.find("#column_customization_options .list_wrapper").scrollTop(0);
                jQuery("#column_customization .customize_btn, .cust_btn").trigger("click");
            },this));
            tableContainer.on("click.table_view","#column_customization #apply_reorder",$.proxy(function(){
                var selectdCols = this.columnCustomizerEle.find("#customizable_columns .vis_col");
                var columns = {};
                var index = 1; //Starting position for columns
                var frozenCols = [];
                for(var i=0; i<selectdCols.length; i++){
                    var ele = $(selectdCols[i]);
                    var parent = ele.closest(".line-item");
                    var immediateParent = ele.closest(".child-line-item").length ? ele.closest(".child-line-item") : ele.closest(".line-item");
                    if(immediateParent.hasClass("frozen")){
                        frozenCols.push(ele.val());
                    }
                    var position =  index + parent.index();
                    if(this.GROUPED_COLUMNS && this.GROUPED_COLUMNS[ele.val()]){
                        for(var col in this.GROUPED_COLUMNS){
                            if(this.GROUPED_COLUMNS[col] == this.GROUPED_COLUMNS[ele.val()]){
                                columns[col] = position;
                            }
                        }
                    }else{
                        columns[ele.val()] = position;
                    }
                }
                var payload = {columns:columns, frozen_columns: frozenCols};
                if (this.selectedWorkspace != undefined && this.selectedWorkspace != ''){
                    payload['workspace_id'] = this.selectedWorkspace;
                }
                $.ajax({
                    url: this.colUpdateAPI,
                    type:"POST",
                    beforeSend: function(jqXHR, settings){
                        if(window.APP_ENV === "development"){
                          settings.crossDomain = true;
                          settings.xhrFields = { withCredentials: true }
                        }
                    },
                    contentType: "application/json",
                    data: ItilUtil.protoJSONStringify(payload),
                    success: $.proxy(function(){
                        jQuery("#column_customization_options").hide();
                        this.colUpdateCallback(columns);
                    },this),
                    error: function(e){
                        toastr.error(I18n.t("js_translations.ticket_table_ui.error_msg"));
                    }
                });

            },this));
            tableContainer.on("click.table_view","#column_customization_options input[type='checkbox']", $.proxy(function(e){
                var state = $(e.target).prop("checked");
                var $parent = $(e.target).closest(".child-line-item").length ? $(e.target).closest(".child-line-item") : $(e.target).closest(".line-item");
                var lastFrozen = $("#column_customization_options").find(".frozen:last");
                var frozenIndex = lastFrozen.hasClass("child-line-item") ? lastFrozen.closest(".line-item").index() : lastFrozen.index();
                var frozenState = state && $(e.target).closest(".line-item").index() <= frozenIndex;
                $(e.target).toggleClass("vis_col",state);
                if($(e.target).hasClass("first_level")){
                    var childItems = $parent.find(".second_level");
                    var selectedChecks = state ? this.columnCustomizerEle.find("input:checked").length + childItems.length : this.columnCustomizerEle.find("input:checked").length;
                    if(childItems.length > 0 && selectedChecks <= this.colLimit){
                        childItems.prop("checked",state).toggleClass("vis_col",state);
                    }
                    $parent.toggleClass("frozen", frozenState).find(".child-line-item").toggleClass("frozen",frozenState);
                }else{
                    $parent.toggleClass("frozen",frozenState);
                }
                var $checkBoxes = this.columnCustomizerEle.find("input[type='checkbox']");
                var colLimitExceeded = $checkBoxes.filter(":checked").length >= this.colLimit;
                $checkBoxes.filter(":not(:checked)").prop("disabled", colLimitExceeded);
            },this));
            tableContainer.on("keydown.table_view","#column_customization_search_text", function(e){
                if(e.keyCode==13){ // To prevent default jQuery form submit behaviour 
                    e.preventDefault();
                    e.stopPropagation();
                }
            });
            tableContainer.on("keyup.table_view","#column_customization_search_text", $.proxy(function(e){
                switch(e.keyCode) {
                    case 13: // enter
                    case 27: // escape
                    case 38: // up arrow
                    case 40: // down arrow
                        e.preventDefault();
                        e.stopPropagation();
                        break;
                    default:
                        var term = $(e.target).val();
                        var $items = this.columnCustomizerEle.find(".line-item-element");
                        $(".line-item").addClass("hide");
                        var regExp = new RegExp(term.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
                        $items.filter(function(){
                            return regExp.test($(this).attr('data-name'));
                        }).closest(".line-item").removeClass("hide");
                        var noDataMsg = this.columnCustomizerEle.find(".list_wrapper .line-item:not(.hide)").length;
                        this.columnCustomizerEle.find("#no_results").toggleClass("hide",!!noDataMsg);
                    }
            },this));
        },
        loader: function(showLoader){
            jQuery("#table-list-view").toggleClass("hide",showLoader);
            jQuery("#table_view_loader").toggleClass("hide",!showLoader);
        },
        unbindEvents: function(){
            $("#table-list-view").off(".table_view");
        }
    }
}(jQuery));
