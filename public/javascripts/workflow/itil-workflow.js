jQuery(document).ready(function(){

    // Helper function to show limit errors and cleanup
    function showLimitError(editor, translationKey, message) {
      toastr.error(message || translate(translationKey));
      editor.resetColorsForEdges();
      WF_UTILS.allowNodeActions(true);
      jQuery('.copy-source-node').removeClass('copy-source-node');
    }

    function WorkflowEditor(){
      this.canvasContainer = d3.select("#canvas-container");
      this.jcanvasContainer = jQuery('#canvas-container');
      this.jstage = jQuery(".stage");
      this.jsidebar = jQuery(".workflow-sidebar");
      this.jwfcontainer = jQuery('.workflow-container');
      this.jdragClonedNode = jQuery('#drag-clone-node');
      this.rectHeight = 68;
      this.rectWidth = 179;
      this.imageSize = 40;
      this.imgWidth = this.imageSize/2;
      this.hoverImgSize = 15;
      this.downEdgeDistance = 87;
      this.leftEdgeDistance = 87;
      this.nodeHeight = this.rectHeight + 2;
      this.nodeWidth = this.rectWidth + this.imgWidth;
      this.arrowHeight = 14;
      this.arrowWidth = 12;
      this.circleDiameter = 12;
      this.canvasPadding = { top: 100, left: 100 + this.imgWidth };
      this.nodes = [];
      this.edges = [];
      this.edgesHash = [];
      this.heightInterval = this.nodeHeight + this.downEdgeDistance;
      this.widthInterval = this.nodeWidth + this.leftEdgeDistance;
      this.maxCols = 1;
      this.maxRows = 1;
      this.grid = {};
      this.rectDimension = {x: 20, y: 1};
      this.textDimension = {x: 50, y: 38};
      this.imageDimension = {y: 15};
      this.errorImgWidth = 42;
      this.errorImgHeight = 15;
      this.movingNodes = {};
      this.deletedEvents = [];
      this.cachedNodes = [];
      this.prevStepNodeXY = {};
      this.rejected_node_ids = [];
      this.rejected_link_ids = [];
      this.getNodeInfo = {};
      this.palleteInfo = {};
      this.dragNodeSelector = ["#drag-clone-node"];
      this.common_params = {};
      this.wf_node_count = jQuery.extend(true, {}, WORKFLOW_CONSTANTS.NODE_RANGE);
      this.subflowHash = {};
      var OFFSCREEN_POS = { top: "-10000px", left: "-10000px" };

      this.addNodeInfo = function(nodeType, key){
        var node_type = nodeType.toLowerCase(),
            info_obj = { 
                cls: "drag-source workflow-"+node_type, 
                icon_class : "wf-icon ficon-wf-"+node_type, 
                "img-type": nodeType, 
                text : I18n.t('js_translations.workflow_general.'+((key && key.toLowerCase()) || node_type))
            };
        this.dragNodeSelector.push("#drag-"+node_type+"-img");
        this.getNodeInfo[nodeType] = { 
            icon_class : info_obj.icon_class,
            block_type: nodeType, 
            label: info_obj.text
        }
        if (nodeType !== window.SUBFLOW.NODES[0]) {
          this.palleteInfo[nodeType] = info_obj;
        }
      };
      this.addBasicNodes = function(){
        // 'event' fallback is required for alert cases
        const nodes = window.WORKFLOW.BASIC_NODES[workflow_type || 'event'];
        nodes.forEach(nodeType => this.addNodeInfo(nodeType));
      };
      this.addBasicNodes();
      
      var reader_modules = ['ticket', 'problem', 'change', 'release'];
      
      this.addExtraNodes = function(workflow_type) {
        if (this.common_params.lookup_feature && !window.isWaasBasedAssetWorkflow){
          this.addNodeInfo('READER');
        }
  
        if (this.common_params.orchestration_feature){
          this.addNodeInfo('ORCHESTRATION', 'App');
        }
        if(!window.isWaasBasedAssetWorkflow){
          this.addNodeInfo('PARSER');
          this.addNodeInfo('EXPRESSION');
        }

        this.addNodeInfo('WEBREQUEST');
  
        if(workflow_type != 'schedule'){
          this.addNodeInfo('TIMER');
        }

        if (window.loopNodeEnabled && window.loopFeatureEnabled && !window.isSubflow && !window.LOOP.INCOMPATIBLE_MODULES[workflow_module]) {
          this.addNodeInfo(window.LOOP.NODE_TYPE);
        }
        if (workflow_type === window.SUBFLOW.NAME) {
          this.addNodeInfo(window.SUBFLOW.NODES[0]);
          ++this.wf_node_count.EVENT;
        } else if (window.subflowEnabled && window.subflowFeatureEnabled && workflow_module !== 'asset') {
          this.addNodeInfo(window.SUBFLOW.NODE_TYPE);
        }
      }

      this.addAlertExtraNodes = function() {
        this.addNodeInfo('READER');
        if(this.common_params.orchestration_feature) {
          this.addNodeInfo('ORCHESTRATION', 'App');
        }
        this.addNodeInfo('PARSER');
        this.addNodeInfo('TIMER');
        this.addNodeInfo('WEBREQUEST');
      }

      this.createPallete = function(palleteObj){
          var icon = jQuery("<span>").attr({"class": palleteObj.icon_class, "img-type": palleteObj["img-type"]}),
              div  = jQuery("<div>").addClass(palleteObj.cls).append(icon);

          div.append(jQuery("<div>").text(palleteObj.text));
          this.jsidebar.find(".workflow-nodes").append(div);

          // add node label to drag node img
          this.jwfcontainer.find("#drag-" + palleteObj["img-type"].toLowerCase() + "-img").append(palleteObj.text);
      };

      this.createMorePallete = function(palleteObj){
         var li_element = '';
         jQuery.each(palleteObj, function(){
          li_element += "<li><div class='"+this.cls+" wf-more-pallete'><span class='"+this.icon_class+"' img-type='"+this.img_type+"'></span><div class='option-label'>"+this.text+"</div></div></li>";
         });
         var more_div = "<div class='more-option'><div class='btn-group buttons_container dropup'>"+ "<button class='btn btn-primary dropdown-toggle ficon-more wf-more-option' data-toggle='dropdown' id='wf_more_options'></button>"+
         "<ul class='dropdown-menu' id='pallete-more'>"+li_element+"</ul>"+"</div><p class='more-label'>"+I18n.t('js_translations.workflow_general.more')+"</p></div>"
        this.jsidebar.find('.workflow-nodes').append(more_div);
      };

      this.createLHSPallete = function(){
          for(var i in this.palleteInfo ){
            this.palleteInfo[i].text = this.getNodeInfo[i].label;
            if (i === 'SCHEDULE' || (i === 'READER' && this.common_params.bo_in_grace_period)) continue;
            this.createPallete(this.palleteInfo[i]);
          }

          this.dragNodeSelector = this.dragNodeSelector.join(',');
      };

      this.getNodeText = function(node){        
        var editor = this;

        // set subflow node label from meta
        if ((node.block_type === window.SUBFLOW.NODE_TYPE) && node.subflow_id) {
          const meta = editor.subflowsMeta[node.subflow_id];
          // null check to handle deleted subflow meta
          if (meta) {
            return meta.name;
          }
        }

        if(node.label){
          return unescapeHtml(node.label);
        }
        else{
          return unescapeHtml(editor.getNodeInfo[node.block_type].label);
        }
      };

      this.resetColorsForEdges = function(){
        var hoverLinks = this.jcanvasContainer.find('.hover-link'),
            rejectedLinks = this.jcanvasContainer.find('.rejected-link');

        if(hoverLinks.length != 0){
          hoverLinks.removeClass('hover-link hover-add-link hover-remove-link active-hover');
          hoverLinks.find(".add-img, .reject-img").hide();
          hoverLinks.find(".circle").show();
          hoverLinks.find("path").attr("stroke", "grey");
          hoverLinks.find(".arrow").css('color','grey');
        }
        
        if(rejectedLinks.length != 0){
          rejectedLinks.find('.arrow').css('color', '').end().find('.delete-node').show().prev('.circle').hide();
        }
        
        this.resetErrorNodeEdges();
        
        if(this.nodes.length != 1)
            this.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();
      };

      this.resetErrorNodeEdges = function(){
        var errorNodes = this.jcanvasContainer.find(".error-connection-div");
        if(errorNodes.length != 0){
            errorNodes.find('path').show()
                .end().find('path.connection').hide()
                .end().find('.circle').hide()
                .end().find('.error-img').show()
                .end().find('.error-connection').attr("stroke", "#fc3c2d")
                .end().find('span.arrow').css("color", "#fc3c2d");
        }
      };

      this.hasConnection = function(node){
        return node.has_connection == 1 || node.has_connection == -1;
      };

      this.hasDownConnection = function(node){
        return node.has_down_connection == 1 || node.has_down_connection == -1;
      };

      this.getCellIndex = function(canvasCoords, zoom) {
        var col = Math.ceil(canvasCoords.x / (this.widthInterval * zoom));
        var row = Math.ceil(canvasCoords.y / (this.heightInterval * zoom));
        return { col: col, row: row };
      }

      this.getNodeData = function (col, row) {
        var cellID = 'C' + col + 'R' + row;
        var cellObj = this.grid[cellID];
        if (cellObj && cellObj.node_present) {
          return cellObj.node_data;
        }
        return null;
      }

      this.toCanvasCoordinates = function (x, y, zoom) {
        var canvasOffset = this.jcanvasContainer.offset();
        x -= (canvasOffset.left + (this.canvasPadding.left * zoom));
        y -= (canvasOffset.top + (this.canvasPadding.top * zoom));
        return { x: x, y: y };
      }

      this.toCellCoordinates = function (canvasCoords, zoom) {
        // If modulo results in 0 (e.g., user is exactly on the cell edge),
        // fallback to cell width/height to avoid logic issues later.
        var cellWidth = (this.widthInterval * zoom), cellHeight = (this.heightInterval * zoom);
        var x = (canvasCoords.x % cellWidth) || cellWidth;
        var y = (canvasCoords.y % cellHeight) || cellHeight;
        return { x: x, y: y };
      }

      this.getCurrentHoveredNode = function(pageX, pageY, event) {
        var zoom = this.jstage.attr('zoom-value') || 1;
        var canvasCoords = this.toCanvasCoordinates(pageX, pageY, zoom);
        var index = this.getCellIndex(canvasCoords, zoom);
        var nodeData = this.getNodeData(index.col, index.row);
        var nodeHeight = this.nodeHeight * zoom;
        var nodeWidth = this.nodeWidth * zoom;
        var isVertical = false;
        
        var cellCoords = this.toCellCoordinates(canvasCoords, zoom);
        var isInsideNodeRegion = (cellCoords.x < nodeWidth && cellCoords.y < nodeHeight);

        if (nodeData) {
          if (isInsideNodeRegion) {
            var supportsBothDirections = (nodeData.target == null) || this.supportsTwoTargets(nodeData);
            if (supportsBothDirections) {
              isVertical = (cellCoords.x < (nodeWidth * 0.75)); // if x inside 75% of node width
            }
            else {
              isVertical = !!this.edgesHash[nodeData.id + 'VLink'];
            }
          }
          else if (cellCoords.x < nodeWidth) {
            isVertical = true;
          }
          else if (cellCoords.y < nodeHeight) {
            isVertical = false;
          }
          else {
            nodeData = null;
          }
        }
        else {
          if (isInsideNodeRegion) {
            isVertical = (cellCoords.x > (nodeWidth * 0.25));
            nodeData = isVertical ?
              this.getNodeData(index.col, index.row-1) :
              this.getNodeData(index.col-1, index.row);
          }

          // Check if hovered over a link and try to resolve the node from that path
          if (!nodeData) {
            var hoverEle = jQuery(event.target);
            var linkNodeEle = hoverEle.parents('.link');
            if (linkNodeEle.length) {
              var id = linkNodeEle.attr('id');
              var linkNodeObj = this.edgesHash[id] || {};
              var pathNodes = linkNodeObj.lineNodes || linkNodeObj.stepNodes;
              var currentCellID = 'C' + index.col + 'R' + index.row;

              if (pathNodes instanceof Array && pathNodes.includes(currentCellID)) {
                nodeData = linkNodeObj.source;
                isVertical = id.includes('VLink');
              }
            }
          }
        }
        
        return {
          data: nodeData,
          isVertical: isVertical
        };
      };

      this.dragEvent = function(element, node_type, d3Event){
          var event = d3.event || d3Event;
          var eventArgs = event.type == "mousemove" ? event : event.sourceEvent;
          var editor = this, scl = jQuery('.stage').attr('zoom-value') || 1,
          dragged_ele_type = node_type ? node_type :jQuery(element).find("span").attr("img-type"), scroll_left = editor.jstage.scrollLeft();
          editor.isTaskSendApprovalMail = false;
          editor.rejectNode = false;

          var current_node_x = eventArgs.pageX,
              current_node_y = eventArgs.pageY, parent_ele, is_vertical = false,
              current_hovered_node;

          var hoveredNode = this.getCurrentHoveredNode(current_node_x, current_node_y, eventArgs);
          current_hovered_node = hoveredNode.data;
          is_vertical = hoveredNode.isVertical;

          editor.jcanvasContainer.find('.appr_info_text').hide();
          editor.jcanvasContainer.find(".dummy-link .label-type").hide();

          if(node_type)
            editor.jdragClonedNode.css({top: current_node_y, left: current_node_x , display: "inline"});
          else
            editor.jwfcontainer.find("#drag-"+ dragged_ele_type.toLowerCase()+ "-img").css({top: current_node_y, left: current_node_x , display: "flex"});
                    
          if(current_hovered_node)
            connected_parent = editor.jcanvasContainer.find("#"+ current_hovered_node.id + (is_vertical ? "VLink" : "HLink"));
                    
          editor.resetColorsForEdges();


          if(editor.nodes.length == 1){
              parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-edge");                        
              current_hovered_node = editor.nodes[0];
          }
          else if(current_hovered_node){
            if(_.include(WORKFLOW_CONSTANTS.SINGLE_TARGET_NODES, current_hovered_node.block_type) || current_hovered_node.block_type == "ACTION" && !current_hovered_node.hasOwnProperty("type")){
              if(current_hovered_node.target){
                parent_ele = connected_parent;
                editor.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();  
              }
              else{
                if(is_vertical){                            
                  editor.createEdgeForDownNode(current_hovered_node);
                  parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-down-edge");
                }
                else{
                  editor.createEdgeForLeftNode(current_hovered_node.x, current_hovered_node.y);
                  parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-edge");
                }
              }
            }
            else if(editor.supportsTwoTargets(current_hovered_node)){
                if(current_hovered_node.target == null){
                    if(is_vertical){
                      editor.createEdgeForDownNode(current_hovered_node);
                      parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-down-edge");
                    }
                    else{
                      editor.createEdgeForLeftNode(current_hovered_node.x, current_hovered_node.y);
                      parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-edge");
                    }
                }
                else if(current_hovered_node.target[1] && !current_hovered_node.target[0] && is_vertical){
                  editor.createEdgeForDownNode(current_hovered_node);
                  parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-down-edge");
                }
                else if((current_hovered_node.target[1] && current_hovered_node.target[0]) || 
                  ( current_hovered_node.target[1] && !current_hovered_node.target[0] && !is_vertical) || 
                  (!current_hovered_node.target[1] && current_hovered_node.target[0] && is_vertical)){
                  parent_ele = connected_parent;
                  editor.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide(); 
                }
                else if(!current_hovered_node.target[1] && current_hovered_node.target[0] && !is_vertical){ 
                  editor.createEdgeForLeftNode(current_hovered_node.x, current_hovered_node.y);
                  parent_ele =  editor.jcanvasContainer.find(".dummy-link#new-node-edge");
                }
                if(!editor.isSpecialNode(current_hovered_node)) {
                    editor.jcanvasContainer.find(".dummy-link .label-type.plain").show();
                }
            }
          }
          if (window.nodeInsertionValidatorEnabled) {
            if(parent_ele){
              if(parent_ele.hasClass("error-connection-div")){
                parent_ele.find("path").show();
                parent_ele.find("path.error-connection").hide();
                parent_ele.find(".error-img").hide();              
              }

              const isNodeEligible = window.gridValidator.nodeInsertionValidator.validate(current_hovered_node, dragged_ele_type, is_vertical);

              if (_.include(WORKFLOW_CONSTANTS.LEAF_NODES, current_hovered_node.block_type)) {
                var next_node = current_hovered_node.target && _.find(editor.nodes, function (obj) {
                  return current_hovered_node.target == obj.id && obj.block_type == "EVENT";
                });
                if (editor.isSpecialNode(current_hovered_node)) {
                  if (!(
                    next_node && (dragged_ele_type == "CONDITION" || dragged_ele_type == "EVENT") ||
                    dragged_ele_type == "EVENT" ||
                    (current_hovered_node.type === 'approval' && next_node && next_node.block_type == 'EVENT' && _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, dragged_ele_type.toLowerCase())) ||
                    dragged_ele_type == "READER"
                  )) {
                    if (editor.isApprovalAction(current_hovered_node)) {
                      editor.jcanvasContainer.find(".dummy-link .label-type.appr-label").show();
                    }
                  }
                }
              }

              if (isNodeEligible) {
                editor.showAddLink(parent_ele);
              } else {
                editor.showRejectLink(parent_ele);
              }

              parent_ele.find(".circle").hide();   
              editor.current_hovered_node = current_hovered_node;   
              editor.parent_ele = parent_ele;   
            }
            else{
              if(current_hovered_node) { 
                editor.isTaskSendApprovalMail= this.isTaskApprovalAction(current_hovered_node);
              }
              editor.current_hovered_node = {};
              editor.parent_ele = {};
            }
            return;
          }
          // Remove this if & else block during flag cleanup of 'er_wf_node_rule_validator'
          if(parent_ele){
            // Initially for alert workflow automators, We wont allow multistaging and hence
            // creation of another event is not allowed.
            if(dragged_ele_type == "EVENT" && (workflow_module === 'alert' || window.isWaasBasedAssetWorkflow)) {
              editor.showRejectLink(parent_ele);
            }
            if(parent_ele.hasClass("error-connection-div")){
              parent_ele.find("path").show();
              parent_ele.find("path.error-connection").hide();
              parent_ele.find(".error-img").hide();              
            }
            if(_.include(WORKFLOW_CONSTANTS.LEAF_NODES, current_hovered_node.block_type)){
              var next_node = current_hovered_node.target && _.find(editor.nodes, function(obj){
                return current_hovered_node.target == obj.id && obj.block_type == "EVENT";
              });
              
              if(editor.isSpecialNode(current_hovered_node)){
                if(next_node && (dragged_ele_type == "CONDITION" || dragged_ele_type == "EVENT")) {
                    editor.showRejectLink(parent_ele)
                }
                else if(dragged_ele_type == "EVENT"){
                    if(current_hovered_node.type !== 'approval' || (current_hovered_node.type === 'approval' && current_hovered_node.hidden_stage_id))
                        editor.showRejectLink(parent_ele);
                    else
                        editor.showAddLink(parent_ele);
                }
                else if(current_hovered_node.type === 'approval' && next_node && next_node.block_type == 'EVENT' && _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, dragged_ele_type.toLowerCase())){
                  editor.showRejectLink(parent_ele);
                }
                else if (dragged_ele_type == "READER"){
                  if (next_node && (next_node.block_type === "EVENT")){
                    editor.showRejectLink(parent_ele);
                  }
                  else{
                    editor.showAddLink(parent_ele);
                  }
                }
                else{
                  editor.showAddLink(parent_ele);
                  if(editor.isApprovalAction(current_hovered_node)){
                    editor.jcanvasContainer.find(".dummy-link .label-type.appr-label").show();
                  }
                }
              }
              else{
                if(next_node && (dragged_ele_type == "CONDITION" || dragged_ele_type == "EVENT" || dragged_ele_type === "READER"))
                  editor.showRejectLink(parent_ele);
                else if(next_node && next_node.block_type == 'EVENT' && _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, dragged_ele_type.toLowerCase()))
                  editor.showRejectLink(parent_ele);
                else
                  editor.showAddLink(parent_ele);
              }         
            }
            else if(current_hovered_node.block_type == "CONDITION"){
              if(_.include(WORKFLOW_CONSTANTS.COND_TARGET_NODES, dragged_ele_type)){
                  var vertical_next_node =  _.find(editor.nodes, function(obj){
                    return current_hovered_node.target != null && current_hovered_node.target[0] && current_hovered_node.target[0] == obj.id;
                  });
                                
                  var horizontal_next_node =  _.find(editor.nodes, function(obj){               
                    return current_hovered_node.target != null && current_hovered_node.target[1] && current_hovered_node.target[1] == obj.id;            
                  });
                                    
                  var vertical_only_error_event =  vertical_next_node && vertical_next_node.block_type == "EVENT" && (horizontal_next_node ? horizontal_next_node.block_type != "EVENT" : true);
                  var horizontal_only_error_event = horizontal_next_node && horizontal_next_node.block_type == "EVENT" && (vertical_next_node ? vertical_next_node.block_type != "EVENT" : true);
                  var both_error_events = vertical_next_node && horizontal_next_node && vertical_next_node.block_type == "EVENT" && horizontal_next_node.block_type == "EVENT";
                  var vertical_no_error_event = vertical_next_node ? vertical_next_node.block_type != "EVENT" : true;
                  var horizontal_no_error_event = horizontal_next_node ? horizontal_next_node.block_type != "EVENT" : true;
                  var no_error_event = vertical_no_error_event && horizontal_no_error_event;
                  // Scheduled Workflow's Primary Condition Node Should Not have a 'NO branch'
                  if((!window.isLoop && workflow_type == 'schedule') && current_hovered_node.block_type == 'CONDITION' && current_hovered_node.id == 'C2R1' && is_vertical){
                      editor.showRejectLink(parent_ele);
                  } else if(_.include(WORKFLOW_CONSTANTS.COND_BRANCHING_TRAGETS, dragged_ele_type) || (dragged_ele_type == "CONDITION" && no_error_event)){
                    editor.showAddLink(parent_ele);
                  }
                  else if(dragged_ele_type == "CONDITION" && (vertical_only_error_event || horizontal_only_error_event || both_error_events)){                                                              
                      if(both_error_events)
                        editor.showRejectLink(parent_ele);
                      else{                             
                        if((vertical_only_error_event && !is_vertical) || (horizontal_only_error_event && is_vertical))
                          editor.showAddLink(parent_ele);
                        else
                          editor.showRejectLink(parent_ele);                      
                      }                                                                 
                  }
                  else{
                    editor.showRejectLink(parent_ele);
                  }
              }
              else{
                //Dragged element is event case
                editor.showRejectLink(parent_ele);                      
              }
            }
            else if(current_hovered_node.block_type === "READER"){
              var next_node = _.find(editor.nodes, function(obj){
                return current_hovered_node.target && current_hovered_node.target == obj.id;
              });
              if (((!_.include(WORKFLOW_CONSTANTS.LEAF_NODES, dragged_ele_type)) &&  next_node && (next_node.block_type === "EVENT")) || dragged_ele_type === "EVENT" ){
                editor.showRejectLink(parent_ele);
              }
              else{
                editor.showAddLink(parent_ele);
              }
            }
            else if(current_hovered_node.block_type === "PARSER"){
              var next_node = _.find(editor.nodes, function(obj){
                return current_hovered_node.target && current_hovered_node.target == obj.id && obj.block_type == "EVENT";
              });
              if (((!_.include(WORKFLOW_CONSTANTS.LEAF_NODES, dragged_ele_type)) &&  next_node) || dragged_ele_type === "EVENT" ){
                editor.showRejectLink(parent_ele);
              }
              else{
                editor.showAddLink(parent_ele);
              }
            }
            else if(current_hovered_node.block_type === "SCHEDULE") {
              editor.showRejectLink(parent_ele);
            }
            else{
              //Hovered node is Event/Input case
              var next_node = _.find(editor.nodes, function(obj){
                return current_hovered_node.target && current_hovered_node.target == obj.id;
              });
              if(dragged_ele_type == "EVENT" || ((_.include(WORKFLOW_CONSTANTS.EVENT_LINK_ERROR, dragged_ele_type)) && next_node && (next_node.block_type == "EVENT")))
                editor.showRejectLink(parent_ele);              
              else
                editor.showAddLink(parent_ele);
            }
            
            parent_ele.find(".circle").hide();   
            editor.current_hovered_node = current_hovered_node;   
            editor.parent_ele = parent_ele;                  
          }
          else{
            if(current_hovered_node) { 
              editor.isTaskSendApprovalMail= this.isTaskApprovalAction(current_hovered_node);
            }
            editor.current_hovered_node = {};
            editor.parent_ele = {};
          }   
      };

      this.dragEndEvent = function(element, node_type){
        var editor = this;                    
        editor.cachedNodes = [];                 
        editor.jwfcontainer.find(this.dragNodeSelector).css(OFFSCREEN_POS);
        editor.jcanvasContainer.find(".dummy-link .label-type").hide();

        if(editor.isTaskSendApprovalMail) {
          toastr.error(translate('special_node_disabled'));
          this.resetDragState();
          editor.isTaskSendApprovalMail=false;
          return false;
        }

        if (jQuery.isEmptyObject(editor.current_hovered_node)) {
          this.resetDragState();
          return;
        }

        var realign_nodes = true,
        block_type = node_type ? node_type : jQuery(element).find("span").attr("img-type"),
        parent_ele = editor.parent_ele,
        is_new_node;
        
        if(parent_ele && parent_ele.length != 0 && !editor.rejectNode) {
          var parent_ele_id = parent_ele.attr("id");
          is_new_node = (parent_ele_id === "new-node-edge" || parent_ele_id === "new-node-down-edge");

          // send_approval_mail node cannot be cloned as a non-leaf node
          var nodeCopiedToClone = jQuery('.copy-source-node[id]');
          if(nodeCopiedToClone.length) {
            if(!is_new_node && this.isTaskApprovalAction(workflowEditor.grid[nodeCopiedToClone[0].id])) {
              toastr.error(translate('special_node_disabled'));
              this.resetDragState();
              editor.current_hovered_node = {};
              return false;
            }
          }

          
          // Check if branch limit is reached for this node type
          if (NodeLimitsUtil.isBranchLimitReached(block_type, this)) {
            return false;
          }

          // Check if node limits are reached
          if (NodeLimitsUtil.isNodeLimitReached(block_type, this)) {
            return false;
          }

          var parent_ele_x = parseInt(parent_ele.css("left")),
          parent_ele_y = parseInt(parent_ele.css("top"));
          parent_ele.find(".add-img").hide();
          parent_ele.find(".circle").show();                                
          editor.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();          
          var edge_obj = _.find(editor.edges, function(obj){
              return obj.domID == parent_ele_id;
          });
          if(parent_ele.hasClass("down")){                
            if(!is_new_node && parent_ele.find("svg").height() > editor.downEdgeDistance)
              realign_nodes = false;                            
            editor.adjustLayoutOfNodes(editor.current_hovered_node, parent_ele_x, parent_ele_y + editor.downEdgeDistance, block_type, false, is_new_node, realign_nodes, edge_obj && edge_obj.stepDirectionChanged); 
          }
          else{                
            if(!is_new_node && parent_ele.find("svg").width() > editor.leftEdgeDistance)
              realign_nodes = false;               
            editor.adjustLayoutOfNodes(editor.current_hovered_node, parent_ele_x + editor.leftEdgeDistance, parent_ele_y, block_type, true, is_new_node, realign_nodes, edge_obj && edge_obj.stepDirectionChanged);  
          }
          editor.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();
          editor.resetColorsForEdges();
        }
        else {
          editor.jcanvasContainer.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();
          editor.jwfcontainer.find("#drag-clone-node").css(OFFSCREEN_POS).html('');
          if(editor.nodes.length === 1) {
            editor.jcanvasContainer.find(".dummy-link#new-node-edge").show();
          }
          this.resetDragState();
        }
        editor.current_hovered_node = {};         
      };  

      this.resetDragState = function() {
        this.resetColorsForEdges();
        WF_UTILS.allowNodeActions(true);
        jQuery('.copy-source-node').removeClass('copy-source-node');
        this.jwfcontainer.find("#drag-clone-node").css(OFFSCREEN_POS).html('');
      };

      this.attachDragEvents = function(){
          var editor = this;
          var rafDragId = null;
          if (window.nodeInsertionValidatorEnabled) {
            window.gridValidator.nodeInsertionValidator.init(workflow_module, workflow_type);
          }
          d3.selectAll(".drag-source").call(
              d3.drag()
              .on("drag", function(){
                  editor.nodeDragging = true;
                  if(window.IS_WORKFLOW_CLIENT_RENDER && wfStatus != workflowStatusList["draft"]) {
                    return;
                  }
                  var element = this;
                  var event = d3.event;
                  if (!rafDragId) {
                    rafDragId = requestAnimationFrame(function() {
                      rafDragId = null;
                      if (!editor.nodeDragging) return;
                      editor.dragEvent(element, undefined, event);
                      editor.jsidebar.addClass("expanded");
                      jQuery(element).addClass("active");
                    });
                  }
              })
              .on("end", function(){
                editor.nodeDragging = false;
                if(window.IS_WORKFLOW_CLIENT_RENDER && wfStatus != workflowStatusList["draft"]) {
                  return;
                }
                editor.dropNode(editor, this);
                editor.jsidebar.removeClass("expanded");
                jQuery(this).removeClass("active");
              })
          );
      };

      this.dropNode = function(editor, element, is_clone){
        if(wfStatus != workflowStatusList["draft"]) { 
            ItilUtil.createConfirmModal({ 
                title: translate("open_draft"), 
                classes: 'itil_new_dialog custom_modal modal-medium',  
                content: '<p>'+translate("draft_create_msg")+'</p>',  
                confirmCallback: editWorkflow,
                cancelCallback: function() {
                  if(is_clone){
                    // during clone modal is cancelled, 'copy-source-node' class is still present, clear the class
                    jQuery('.copy-source-node').removeClass('copy-source-node');
                  }
                }
            }); 
            editor.jwfcontainer.find(this.dragNodeSelector).hide(); 
            editor.jcanvasContainer.find(".dummy-link").hide(); 
        } 
        else{
          try{
            WF_UTILS.allowNodeActions(false);
            editor.dragEndEvent(element, is_clone); 
          }catch(error) {
            WF_UTILS.allowNodeActions(true);
            if(window.isWfBlankFixEnabled) {
              if(editor.cachedNodes.length){
                editor.deleteNode(true); // Clears intermediate nodes when an exception is encountered.
              }
              WF_UTILS.outOfSync(I18n.t('js_translations.workflow_apps.internal_error'));
            }
            workflowLogger.error(error, "Exception in Worflow Editor dropNode()");
          }
        }
      };

      this.attachCloneNodeEvents = function(editor){
        var rafDragId = null;
        this.canvasContainer.on("mousemove", function(){
          if(editor.jcanvasContainer.hasClass('copy-node')){
            editor.nodeDragging = true;
            var element = this;
            var event = d3.event;
            if (!rafDragId) {
              rafDragId = requestAnimationFrame(function() {
                rafDragId = null;
                if (!editor.nodeDragging) return;
                editor.dragEvent(element, window.copy_node_type, event);
              });
            }
          }
        });

        d3.select('body').on("click", function(){
          if(!jQuery(d3.event.srcElement).hasClass('copy-node-btn') && editor.jcanvasContainer.hasClass('copy-node')){
            editor.nodeDragging = false;
            editor.jcanvasContainer.removeClass('copy-node');
            editor.dropNode(editor, this, window.copy_node_type);
          }
        });

        jQuery(document).on("keyup", function(event){
          if(event.which == 27 && editor.jcanvasContainer.hasClass('copy-node')){ // Esc key
            editor.jcanvasContainer.removeClass('copy-node');
            editor.jwfcontainer.find("#drag-clone-node").css(OFFSCREEN_POS).html('');
            jQuery('.copy-source-node').removeClass('copy-source-node');
            editor.resetColorsForEdges();
          }
        });

        jQuery(document).on('click', '.copy-node-btn', function(event){
          event.stopPropagation();
          var copy_node = jQuery(this).closest('.node').addClass('copy-source-node');
          window.copy_node_type = copy_node.attr('block-type');
          editor.jcanvasContainer.addClass('copy-node');
          jQuery('#drag-clone-node').html(copy_node.clone());

          var node_elm = jQuery('#drag-clone-node').find('.node'),
              node_text_elm = node_elm.find('p'),
              node_orch_id = node_text_elm.attr('prefix-id') || ' ';

          node_elm.removeAttr('id style').find('.copy-node-btn').remove();
          node_text_elm.removeAttr('prefix-id').text(translate("copy_of") + node_orch_id + node_text_elm.text());
        });

        jQuery(document).on('click', '.copy-node-from-modal-btn', function(){
          var copy_btn = jQuery('.node.open .copy-node-btn');
          jQuery('#workflow-modal .workflow_close').trigger('click');
          copy_btn.trigger('click');
        });
      };

      this.getPossibleCollidingNodes = function(nodes, is_vertical, is_delete){
        var editor = this,
        _nodes = {},
        _next_nodes = [];        

        function genNode(key){          
          if(is_delete){
            var min = parseInt(Math.min.apply(null, _nodes[key]));
            if(is_vertical){
              return 'C'.concat(key).concat('R').concat(--min);
            }else{
              return 'C'.concat(--min).concat('R').concat(key);
            }            
          }
          else{
            var max = parseInt(Math.max.apply(null, _nodes[key]));
            if(is_vertical){
              return 'C'.concat(key).concat('R').concat(++max);
            }else{
              return 'C'.concat(++max).concat('R').concat(key);
            }  
          }          
        }

        for(var i = 0; i < nodes.length; i++){
          var node = nodes[i];
          if(is_vertical){
            if( !_nodes.hasOwnProperty(editor.getCIndex(node))){ 
              _nodes[editor.getCIndex(node)] = [];
            }
          }else{
            if( !_nodes.hasOwnProperty(editor.getRIndex(node))){ 
              _nodes[editor.getRIndex(node)] = [];
            }
          }
        }

        for(var i = 0; i < nodes.length; i++){
          var node = nodes[i];
          if(is_vertical){
           _nodes[editor.getCIndex(node)].push(editor.getRIndex(node));
          }else{
           _nodes[editor.getRIndex(node)].push(editor.getCIndex(node));
          }
        }

        for(key in _nodes){
          _next_nodes.push(genNode(key));
        }

        return _next_nodes;
      };

      this.getPaddedStringValue = function(value){
          var padding = "000000000000000", 
          value = value.replace(
             /(\d+)((\.\d+)+)?/g,
            function( $0, integer) {
              return padding.slice( integer.length ) + integer;
            }
          );          
          return value;            
      };

      this.assignPaths = function(edge_obj){        
        var editor = this;        
        var source_id = edge_obj.source.id;
        var target_id = edge_obj.target.id;
        var path_obj = {};  // Object of node vs next node array mapping. {node: [rightNode, downNode], ...}

        function pushVisitingArr(nodeId){         
          var node_1, node_2, nextNodeArr;
          var col_index = editor.getCIndex(nodeId);
          var row_index = editor.getRIndex(nodeId);  
          var end_col_index = editor.getCIndex(target_id);
          var end_row_index = editor.getRIndex(target_id);          
          path_obj[nodeId] = [];          

          if(col_index + 1 <= end_col_index)
            node_1 = "C" + (col_index + 1) + "R" + row_index;

          if(row_index + 1 <= end_row_index)
            node_2 = "C" + col_index + "R" + (row_index + 1);

          if(node_1 && (target_id == node_1 || !editor.grid[node_1].node_blocked))
            path_obj[nodeId].push(node_1);

          if(node_2 && (target_id == node_2  || !editor.grid[node_2].node_blocked))
            path_obj[nodeId].push(node_2);
          
          if(nodeId != target_id && path_obj[nodeId].length == 0)
            delete path_obj[nodeId];          

          nextNodeArr = path_obj[nodeId]; // Array of next nodes of a particular node. any one or both of [rightNode, downNode]
          if(nextNodeArr && nextNodeArr.length != 0){
              for(var i = 0; i < nextNodeArr.length; i++){
                // Lengthy L nodes fix 1. Avoiding redundent recursive for the nodes already exisitng in the path_obj
                if(!path_obj[nextNodeArr[i]]) { 
                  pushVisitingArr(nextNodeArr[i]);
                }                                   
              }        
          }          
        }        

        function removeInEligibleNodesFromPathObj(){
          var iterate_again = false;
          for(var key in path_obj){
            if(path_obj[key].length != 0){
                var first_ele = path_obj[key][0];
                if(!path_obj[first_ele])
                  path_obj[key].shift();
                var second_ele = path_obj[key][0];
                if(!path_obj[second_ele])
                  path_obj[key].shift();
                if(path_obj[key].length == 0)
                {
                  delete path_obj[key];
                  iterate_again = true;
                }
            }
          }
          if(iterate_again)
            removeInEligibleNodesFromPathObj();          
        }    

        // Lengthy L nodes fix 2. Computing path arrays from source to target directly. without computing for each visiting node in between them.
        // Key fix.
        function setStepNodes(nodeId, commaSeparatedPath) {

          if(nodeId === target_id) {
            var pathNodesArr = commaSeparatedPath.split(',')
            
            // Lengthy L nodes fix 5. The L path nodes are marked as blocked, so that the next L path is computed without overlapping exising path.
            // Comment this if the workflow is not loaded - possible reason, there could have been no paths without overlapping.
            pathNodesArr.forEach(function(pathNode) {
              editor.grid[pathNode].node_blocked = true;
            });
            
            // Remove source and target nodes from path.
            pathNodesArr.shift();
            pathNodesArr.pop();
            edge_obj.stepNodes = pathNodesArr;  // Array of nodes through which the connection is drawn. eg: ['C2R2', 'C2R3', 'C3R3', ...]
          }
          
          var nextNodeArr = path_obj[nodeId];

          nextNodeArr && nextNodeArr.forEach(function(nextNodeId) {
            // Exit recursion when a valid path is assigned b/w source and target nodes.
            if(!edge_obj.stepNodes.length) {
              setStepNodes(nextNodeId, commaSeparatedPath + ',' + nextNodeId);
            }
          })
        }

        pushVisitingArr(source_id);           
        removeInEligibleNodesFromPathObj();

        edge_obj.stepNodes = [];
        setStepNodes(source_id, source_id);
        // setStepNodes(currentNodeId, commaSeparatedPath);
        // During the first call, currentNodeId is source_id and the path also starts with source_id
      };   
      
      this.isNodeBlocked = function(node_id){
          var editor = this;          
          if(!editor.grid[node_id])
             return false;          
          else if(editor.grid[node_id] && editor.grid[node_id].node_blocked)
            return true;                 
      }; 

      this.willNodeCollide = function(node_arr){
          var editor = this, will_collide = false;                  
          for(var i = 0; i < node_arr.length; i++){
              var node_id = node_arr[i];
              if(editor.isNodeBlocked(node_id)){
                 will_collide = true;
                 break;
              }                               
          }            
          return will_collide;
      };         

      this.setNextNodeInfoForInsertions = function(id){                    
        var editor = this, target;
        if(editor.grid[id].block_type != "CONDITION" || editor.grid[id].block_type === 'ORCHESTRATION' || editor.grid[id].block_type === 'WEBREQUEST')
          target = editor.grid[id].target;
        else{
          target = editor.grid[id].target[0] || editor.grid[id].target[1];        
          if(editor.grid[id].target[0]){
             if(editor.grid[id].block_type == "ACTION") //Approval action
                editor.grid[id].next_condition_type = 2;
             else              
                editor.grid[id].next_condition_type = 0;
          }
          else            
            editor.grid[id].next_condition_type = 1;                       
        }
        editor.grid[id].next_node_id = editor.grid[target].wf_node;          
      };

      this.removeElseNodes = function(id, is_vertical, is_special){ // remove V or H nodes
        var editor = this, connected_nodes;
        if(is_special){ // for deleting approval nodes
          connected_nodes = editor.getConnectedNodes(id, is_vertical);
          editor.clonednodes = editor.nodes;
        }
        else
          connected_nodes = editor.getConnectedNodes(id, is_vertical); // remove V or H nodes

        
        jQuery(connected_nodes).each(function(index, item){ // each connected node ids
          var grid_obj = editor.grid[item];                    
          if(grid_obj.hidden_stage_id) // if item has hidden_stage_id
             connected_nodes.push(grid_obj.hidden_stage_id); // push that id to connected nodes
          if(grid_obj.prev_condition_type && grid_obj.prev_condition_type == "2") // items prev node is approval node
             connected_nodes.push(grid_obj.prev_node_id); // push item prev node id
        });        
        
        connected_nodes = _.uniq(connected_nodes);
        jQuery(connected_nodes).each(function(subindex, subitem){ // each connected node ids
            jQuery(editor.clonednodes).each(function(index, item){ // all clonednodes
              if(item.id == subitem || item.wf_node == subitem){  // connected node is id || wf_node
                if(item.block_type == "EVENT"){                  
                  editor.deletedEvents.push(item.wf_node); // handle EVENT
                }                    
                editor.clonednodes.splice(index, 1); // remove item from clonednodes
                return false;
              }
            });
        });                
      };

      this.changeTargetForNode = function(item, is_vertical){         
        //moving nodes targets will be taken care here           
        var editor = this;               
        if(item.target){
          var rowOrCol = is_vertical ? "Row":"Col";                        
          if(editor.isNodeHavingTwoTargets(item)){
            if(item.target[0])
              item.target[0] = editor["getPrev"+ rowOrCol +"Id"](item.target[0]);
            if(item.target[1])
              item.target[1] = editor["getPrev"+ rowOrCol +"Id"](item.target[1]); 
          }
          else{
            item.target = editor["getPrev"+ rowOrCol +"Id"](item.target);
          }   
        }                                   
      }

     this.reduceXByOneNode = function(right_connected_nodes){    
        var editor = this;
        editor.movingNodes = {};      
        jQuery(right_connected_nodes).each(function(index, item){
          jQuery(editor.clonednodes).each(function(subindex, subitem){
            if(subitem.id == item){
              subitem.x-= editor.widthInterval;
              var wf_node = editor.grid[item].wf_node; 
              subitem.wf_node = wf_node;       
              editor.changeTargetForNode(subitem, false);                 
              cr_obj = editor.getCandR(subitem.x, subitem.y);                       
              editor.movingNodes[wf_node] = {c: cr_obj.c, r: cr_obj.r}; 
              return false;
            }
          });
        });
      };

      this.reduceYByOneNode = function(down_connected_nodes){ 
        var editor = this;
        editor.movingNodes = {};       
        jQuery(down_connected_nodes).each(function(index, item){
          jQuery(editor.clonednodes).each(function(subindex, subitem){
            if(subitem.id == item){
              subitem.y-= editor.heightInterval;
              var wf_node = editor.grid[item].wf_node;  
              subitem.wf_node = wf_node;
              editor.changeTargetForNode(subitem, true);
              cr_obj = editor.getCandR(subitem.x, subitem.y);
              editor.movingNodes[wf_node] = {c: cr_obj.c, r: cr_obj.r}; 
              return false;
            }
          });
        });
      };

      this.removeOldGridObjects = function(){
        var editor = this, max_rows = editor.maxRows, max_cols = editor.maxCols, grid = editor.grid;
        for(var id in grid){
          if(!grid[id].hasOwnProperty("visible")){
            if( editor.getCIndex(id) > max_cols)
              delete grid[id];
            else if(editor.getRIndex(id) > max_rows)
              delete grid[id];
          }                                     
        }
      }; 

      this.setNextNodeForDeletion = function(id, valid_next_node_id, is_condition){        
        var editor = this, ele = editor.jcanvasContainer.find("#"+id);
        ele.attr("data-next_node_id", editor.grid[valid_next_node_id].wf_node);
        if(is_condition)
          ele.attr("data-next_node_condition", "1");
      }

      this.getValidNextNodeId = function(id, is_condition){
        var editor = this;        
        return is_condition && editor.grid[id].target[1] ? editor.grid[id].target[1] : editor.grid[id].target;
      };     

      this.handleTargetForDeletedNode = function(deleted_node, toggleBranch){ // update target obj for prev node
        var editor = this;
        var prev_connected_id = editor.grid[deleted_node.id].prev_connected_id; // get prev node id from grid obj
        var prev_node = _.find(editor.clonednodes, function(item){
            return  item.id == prev_connected_id; // get prev node obj based on prev node id
        });          
        // deletion b/w nodes
        if(deleted_node.target){        
            if(editor.isNodeHavingTwoTargets(prev_node)){ // if prev node has two targets
                if(editor.isNodeHavingTwoTargets(deleted_node)){ // if current node has two targets
                  if(prev_node.target[0] == deleted_node.id){ // if prev node V == current node
                    if(toggleBranch) // if yes branch is chosen for delete
                      prev_node.target[0] = deleted_node.target[0];
                    else
                      prev_node.target[0] = deleted_node.target[1]; // set prev node target V to current node target H
                  }
                  else{
                    if(toggleBranch) // if yes branch is chosen for delete
                      prev_node.target[1] = deleted_node.target[0];
                    else
                      prev_node.target[1] = deleted_node.target[1]; // set prev node target H to current node target V
                  }
                }
                else{ // if current node has only one target
                  if(prev_node.target[1] == deleted_node.id) // if prev node H == current node
                    prev_node.target[1] = deleted_node.target; // set prev node H to current node target
                  else
                    prev_node.target[0] = deleted_node.target; // set prev node V to current node target
                }
                if(!prev_node.target[0] && !prev_node.target[1]){ // if prev node dont have targets
                  prev_node.target = null; // set prev node target to null
                }
            }
            else{ // if prev node has one target or none
              if(editor.isNodeHavingTwoTargets(deleted_node)) // current node has two targets
              {
                if(toggleBranch && deleted_node.target[0]) // if current node has V
                  prev_node.target = deleted_node.target[0]; // set prev node target to current node V

                else if(deleted_node.target[1]) // if current node has H
                  prev_node.target = deleted_node.target[1]; // set prev node target to current node H

                else
                  prev_node.target = null; // set prev node target to null
              }
              else
                prev_node.target = deleted_node.target; // set prev node target to current node target
            }
        }
        else{
          //leaf node case                  
          if(editor.isNodeHavingTwoTargets(prev_node)){ // if prev node has two targets
              if(prev_node.target[0] == deleted_node.id) // if prev node V == current node
                prev_node.target[0] = null; // set prev node V to null
              else if(prev_node.target[1] == deleted_node.id) // if prev node H == current node
                prev_node.target[1] = null; // set prev node H to null
              if(!prev_node.target[0] && !prev_node.target[1]){ // if prev node dont have targets             
                prev_node.target = null; // set prev node target to null
              }                    
          }
          else // if prev node has only current node connected
            prev_node.target = null;  
        }        
      };

      this.setParamsForDelete = function(id, toggleBranch){
        var editor = this;
        editor.deletedEvents = [];
        editor.clonednodes = editor.nodes.slice();        
        jQuery(editor.clonednodes).each(function(index, item){                  
          if(item.id == id){       
            var deleted_node = item;
            editor.handleTargetForDeletedNode(item, toggleBranch); // update prev node targets
            editor.clonednodes.splice(index, 1); // remove the node from clonednodes
            var colliding_nodes = [];                     
            var right_connected_nodes = editor.getConnectedNodes(id, false); // Get all connected H nodes
            var down_connected_nodes = editor.getConnectedNodes(id, true); // Get all connected V nodes
            var prev_connected_id = editor.grid[id].prev_connected_id; // get prev node id from grid obj
            var prev_node = _.find(editor.clonednodes, function(item){
                return  item.id == prev_connected_id; // get prev node obj based on prev node id
            });   
            var remove_yes_nodes = true;
            if(editor.isNodeHavingTwoTargets(item) && !item.is_new){      
              editor.removeElseNodes(id, !toggleBranch); // remove connected V or H nodes from clonednodes
            }
            if((editor.isNodeHavingTwoTargets(item) && !toggleBranch) || (!editor.isNodeHavingTwoTargets(item) && !item.has_down_connection)){
              remove_yes_nodes = false;
            }

            // current node has V nodes
            if(down_connected_nodes.length != 0 && remove_yes_nodes){
              if(editor.isNodeHavingTwoTargets(item)){ // conditon or approval nodes
                if(toggleBranch && item.target[0] != null){
                    toggleBranch = false;
                }
              }
              colliding_nodes = editor.getPossibleCollidingNodes(down_connected_nodes, !toggleBranch, true);

              var node_index_in_arr = jQuery.inArray(id, colliding_nodes);
              if(node_index_in_arr != -1) // current node is in colliding nodes
                colliding_nodes.splice(node_index_in_arr, 1);              
              if(colliding_nodes.length == 0 || !editor.willNodeCollide(colliding_nodes)){  // no collision
                  editor.reduceYByOneNode(down_connected_nodes); // move up
                  if(editor.isNodeHavingTwoTargets(prev_node)){
                    if(prev_node.target[0] && ((prev_node.target[0] == deleted_node.target) || (prev_node.target[0] == deleted_node.target[0]))) // prev node target is current node
                        prev_node.target[0] = editor.getPrevRowId(prev_node.target[0]); // update V row value
                    else if(prev_node.target[1] && ((prev_node.target[1] == deleted_node.target) || (prev_node.target[1] == deleted_node.target[1])))                      
                        prev_node.target[1] = editor.getPrevRowId(prev_node.target[1]);
                    else if(prev_node.target[1] && (prev_node.target[1] == deleted_node.target[0]))
                        prev_node.target[1] = editor.getPrevRowId(prev_node.target[1]);
                  }
                  else // update target row value
                    prev_node.target  = prev_node.target && editor.getPrevRowId(prev_node.target);
              }
            }
            else if(right_connected_nodes.length != 0 ){ // current node has H nodes
              colliding_nodes = editor.getPossibleCollidingNodes(right_connected_nodes, toggleBranch, true);
              var node_index_in_arr = jQuery.inArray(id, colliding_nodes);
              if(node_index_in_arr != -1) // current node is in colliding nodes
                colliding_nodes.splice(node_index_in_arr, 1);              
              if(colliding_nodes.length == 0 || !editor.willNodeCollide(colliding_nodes)){ // no collision                 
                  editor.reduceXByOneNode(right_connected_nodes); // move left
                  if(editor.isNodeHavingTwoTargets(prev_node)){
                    if(prev_node.target[0] && ((prev_node.target[0] == deleted_node.target) || (prev_node.target[0] == deleted_node.target[0]) || (prev_node.target[0] == deleted_node.target[1])))
                      prev_node.target[0] = prev_node.target[0] && editor.getPrevColId(prev_node.target[0]); // update H col value
                    else if(prev_node.target[1] && ((prev_node.target[1] == deleted_node.target) || (prev_node.target[1] == deleted_node.target[1])))
                      prev_node.target[1] = prev_node.target[1] && editor.getPrevColId(prev_node.target[1]); 
                  }
                  else // update target col value
                    prev_node.target  = prev_node.target && editor.getPrevColId(prev_node.target);
              }                 
            }                                                                                                    

            return false;
          }
        });         
      };      

      this.deleteNode = function(revert_delete){
        try{
          var editor = this;
          editor.nodes = editor.clonednodes;
          if(revert_delete)
            editor.nodes = editor.cachedNodes;
          editor.updateIdsToNodes();                    
          editor.setMaxRowsAndColumns();                              
          editor.removeOldGridObjects();
          editor.createAndUpdateGridWithNodePositions();                                             
          editor.createProperEdges();
          editor.drawNodesAndEdges(); 
        }catch(error){
          if(window.isWfBlankFixEnabled) {
            WF_UTILS.outOfSync(I18n.t('js_translations.workflow_apps.internal_error'));
          }
          workflowLogger.error(error, "Exception in Worflow Editor deleteNode()");
        }
      }

      this.adjustLayoutOfNodes = function(hovered_node, current_node_x, current_node_y, block_type, increase_width, is_new_node, realign_nodes, is_direction_changed){                    
          var editor = this, new_node_obj, new_id, connected_node_ids = [], next_col_id, related_nodes = [], next_row_id, will_collide = false, colliding_nodes = [];
          editor.movingNodes = {};             
          editor.cachedNodes = jQuery.extend(true, [], editor.nodes), anim_H_arr = [], anim_V_arr = [];
          function moveNodesHorizontally(item, hovered_node){               
               var old_id = editor.generateUniqueId(item.x, item.y);
               var wf_node = editor.grid[old_id].wf_node;                                               
               item.x+= editor.widthInterval;                           
               var hovered_node_col = editor.getCIndex(hovered_node.id);
               var new_ele_id = editor.generateUniqueId(item.x, item.y);                              
               //Previous nodes targets of moving nodes changed                          
               var prev_node_id = editor.grid[item.id].prev_connected_id;
               if(prev_node_id){
                  var prev_node = _.find(editor.nodes, function(obj){
                      return obj.id == prev_node_id;
                  });
                  if(editor.isNodeHavingTwoTargets(prev_node) && prev_node.target[1] == old_id)
                    prev_node.target[1] = new_ele_id;
                  else if(editor.isNodeHavingTwoTargets(prev_node) && prev_node.target[0] == old_id)
                    prev_node.target[0] = new_ele_id;
                  else
                    prev_node.target = new_ele_id;
               }
               anim_H_arr.push(new_ele_id);
               cr_obj = editor.getCandR(item.x, item.y);              
               editor.movingNodes[wf_node] = {c: cr_obj.c, r: cr_obj.r};   
          }

          function moveNodesVertically(item, hovered_node){            
              var old_id = editor.generateUniqueId(item.x, item.y);
              var wf_node = editor.grid[old_id].wf_node;   
              item.y+= editor.heightInterval;
              var hovered_node_row = editor.getRIndex(hovered_node.id);
              var new_ele_id = editor.generateUniqueId(item.x, item.y);                            
              var prev_node_id = editor.grid[item.id].prev_connected_id;
              if(prev_node_id){
                var prev_node = _.find(editor.nodes, function(obj){
                    return obj.id == prev_node_id;
                });
                if(editor.isNodeHavingTwoTargets(prev_node) && prev_node.target[1] == old_id)
                    prev_node.target[1] = new_ele_id;
                else if(editor.isNodeHavingTwoTargets(prev_node) && prev_node.target[0] == old_id)
                    prev_node.target[0] = new_ele_id;
                else
                    prev_node.target = new_ele_id;
              }                                        
              anim_V_arr.push(new_ele_id)
              cr_obj = editor.getCandR(item.x, item.y);
              editor.movingNodes[wf_node] = {c: cr_obj.c, r: cr_obj.r}; 
          }
                 
          if(realign_nodes){
            if(increase_width){                            
                if(is_new_node){                   
                  colliding_nodes = editor.getPossibleCollidingNodes([hovered_node.id]);
                }
                else{
                  connected_node_ids = editor.getConnectedNodes(hovered_node.id, false);                          
                  colliding_nodes = editor.getPossibleCollidingNodes(connected_node_ids);
                }                
                will_collide = editor.willNodeCollide(colliding_nodes);                                                                       
                if(will_collide){                            
                    for(var i = 0; i < editor.nodes.length; i++){
                      var item = editor.nodes[i];
                      if(item.x >= current_node_x){                                   
                        moveNodesHorizontally(item, hovered_node);
                      }
                    }
                }                 
                else{              
                    for(var i = 0; i < connected_node_ids.length; i++){
                      var item = connected_node_ids[i];
                      
                      for(var k = 0; k < editor.nodes.length; k++){
                        var sub_item = editor.nodes[k];
                        
                        if(item == sub_item.id){
                          moveNodesHorizontally(sub_item, hovered_node);
                          break;
                        }
                      }
                    }
                }
            }
            else{                
                if(is_new_node){
                  colliding_nodes = editor.getPossibleCollidingNodes([hovered_node.id], true);
                }
                else{
                  connected_node_ids = editor.getConnectedNodes(hovered_node.id, true);                          
                  colliding_nodes = editor.getPossibleCollidingNodes(connected_node_ids, true);
                }               
                will_collide = editor.willNodeCollide(colliding_nodes);                         
                if(will_collide){                                                        
                    for(var i = 0; i < editor.nodes.length; i++){
                      var item = editor.nodes[i];
                      if(item.y >= current_node_y){
                        moveNodesVertically(item, hovered_node);
                      }
                    }
                }  
                else{              
                    for(var i = 0; i < connected_node_ids.length; i++){
                      var item = connected_node_ids[i];
                      
                      for(var k = 0; k < editor.nodes.length; k++){
                        var sub_item = editor.nodes[k];
                        
                        if(item == sub_item.id){                            
                          moveNodesVertically(sub_item, hovered_node);
                        }
                      }
                    }    
                }                               
            }
          }
          
          new_node_obj = {x: current_node_x, y:current_node_y, block_type: block_type};
          new_id = editor.generateUniqueId(new_node_obj.x, new_node_obj.y);
          new_node_obj.id = new_id;
          // TODO to be removed after canvas edit case
          new_node_obj.is_new = true; 
          new_node_obj.is_direction_changed = is_direction_changed;                        
          new_node_obj.is_vertical = !increase_width;
          if(new_node_obj.is_direction_changed)
            new_node_obj.is_vertical = !new_node_obj.is_vertical;
          editor.handleTargetForNodes(hovered_node, new_node_obj, increase_width);                                 
          editor.nodes.push(new_node_obj);

          var source_wf_node = jQuery('.copy-source-node[id]').eq(0).attr('data-wf_node');
          var loggerOptions = {
            event: "Node Insertion",
            currentNode: new_node_obj
          }

          editor.updateIdsToNodes();
          editor.setMaxRowsAndColumns();          
          editor.createAndUpdateGridWithNodePositions(workflow_module !== 'alert', loggerOptions);   
          if(!is_new_node)  
              editor.setNextNodeInfoForInsertions(new_id);                        
          editor.createEdgesFromNodes();           
          editor.drawNodesAndEdges(); 

          // Triggers a click when a node is dragged and dropped
          var new_node_elm = jQuery('#'.concat(new_id));
          if(new_node_elm.attr('data-new') == "true" && source_wf_node){
            var source_node_elm = jQuery('.node[id][data-wf_node="'+source_wf_node+'"]'),
                node_text_elm = source_node_elm.find('p'),
                node_orch_id = node_text_elm.attr('prefix-id') || ' ';

            source_node_elm.addClass('copy-source-node');
            new_node_elm.addClass('copy-target-node').find('p').text(translate("copy_of") + node_orch_id + node_text_elm.text());

            jQuery('.copy-source-node .node-text').trigger('click');
          }
          else{
            new_node_elm.removeClass('copy-target-node');
            editor.jcanvasContainer.find('#'.concat(new_id)).find('.node-text').click();
          }
          workflowLogger.invoke({action: workflowLogger.newNodeInsert, nodeType: block_type, nodeId: new_id});
      };

      this.createProperEdges = function(){
        var editor = this;
        if(editor.nodes.length == 1){
            editor.renderingNodes = _.filter(editor.nodes, function(obj){
              return !obj.hasOwnProperty("visible") || obj.visible != 0;
            });                    
            editor.edges = [];
            editor.edgesHash = {};
            editor.createEdgeForLeftNode(editor.nodes[0].x, editor.nodes[0].y);            
          }
        else            
          editor.createEdgesFromNodes();
      };

      this.getDAttrForStepNodes = function(edge_obj, source_id, target_id, includeSourceDimension, includeTargetDimension, prev_node_id){
        var editor = this, includeNodeDimension, x1_ordinate, x2_ordinate, y1_ordinate, y2_ordinate,        
        includeNodeDimension = includeSourceDimension || includeTargetDimension,                
        sourceXYObj = editor.getXandY(editor.getCIndex(source_id), editor.getRIndex(source_id)),
        targetXYObj = editor.getXandY(editor.getCIndex(target_id), editor.getRIndex(target_id)),      
        x1 = sourceXYObj.x,
        x2 = targetXYObj.x,
        y1 = sourceXYObj.y,
        y2 = targetXYObj.y;

        if(prev_node_id){          
          prevNodeXYObj = editor.getXandY(editor.getCIndex(prev_node_id), editor.getRIndex(prev_node_id));
          prev_node_x = prevNodeXYObj.x;
          prev_node_y = prevNodeXYObj.y;
        }
      
        if(includeNodeDimension){                                      
           if(includeSourceDimension){
              if(x1 == x2){
                x1_ordinate = editor.nodeWidth/2 + editor.imgWidth/2,
                x2_ordinate = editor.nodeWidth/2 + editor.imgWidth/2,
                y1_ordinate = 0,
                y2_ordinate = y2 - y1 - editor.nodeHeight/2;                  
              }
              else{                  
                x1_ordinate = 0,
                x2_ordinate = x2 - x1 - editor.nodeWidth/2 + editor.imgWidth/2,
                y1_ordinate = editor.nodeHeight/2,
                y2_ordinate = editor.nodeHeight/2;

              }
              editor.prevStepNodeXY = { x: x2_ordinate, y: y2_ordinate };
              return "M" + x1_ordinate + "," + y1_ordinate + " L" + x2_ordinate + "," + y2_ordinate; 
           }
           else{            
              if(x1 == x2){
                x2_ordinate =  editor.prevStepNodeXY.x,
                y2_ordinate = editor.prevStepNodeXY.y + y2 - prevNodeXYObj.y;
                edge_obj.target.right_arrow = false;
              }                    
              else{                                  
                x2_ordinate =  editor.prevStepNodeXY.x + x2 - prevNodeXYObj.x,
                y2_ordinate = editor.prevStepNodeXY.y;
                edge_obj.target.right_arrow = true;
              }             
              edge_obj.final_x = x2_ordinate;
              edge_obj.final_y = y2_ordinate;
              return "M" + editor.prevStepNodeXY.x + "," + editor.prevStepNodeXY.y + " L" + x2_ordinate + "," + y2_ordinate;                                
           }                                                                
        } 
        else{          
            x1_ordinate = editor.prevStepNodeXY.x,
            y1_ordinate = editor.prevStepNodeXY.y;

            if(x1 == x2){            
              x2_ordinate =  editor.prevStepNodeXY.x,
              y2_ordinate = editor.prevStepNodeXY.y + y2 - prevNodeXYObj.y;
            }
            else{              
              x2_ordinate = editor.prevStepNodeXY.x + x2 - prevNodeXYObj.x,
              y2_ordinate = editor.prevStepNodeXY.y;
            }
            editor.prevStepNodeXY = { x: x2_ordinate, y: y2_ordinate };
            return "M" + x1_ordinate + "," + y1_ordinate+ " L" + x2_ordinate + "," + y2_ordinate;             
        }   
      };     

      this.findMidpoint = function(pathStr){
        pathStr = pathStr.trim();
        var singular_coordinates = _.uniq(pathStr.replace(/[LM]+/g,'').split(' '));
        var x = [];
        var y = [];

        // get x,y coordinates
        singular_coordinates.each(function(coordinate, index){
          var xy = coordinate.split(',');
          x.push(Number(xy[0]));
          y.push(Number(xy[1]));
        });

        // average of the highest x,y coordinate
        var x_avg = Number(_.last(x)/2);
        var y_avg = Number(_.last(y)/2);

        // min & max of y
        var y_min;
        var y_max;

        var uniq_y = _.uniq(y);
        for(var i=0; i< uniq_y.length; i++){
          if(uniq_y[i] < y_avg){
            y_min = uniq_y[i];
          }

          if(uniq_y[i] > y_avg){
            y_max = uniq_y[i];
            break;
          }
        }

        // determine real y
        var y_actual;
        if(Math.abs(y_max - y_avg) < Math.abs(y_min - y_avg)){
          y_actual = y_max;
        }else if(Math.abs(y_max - y_avg) > Math.abs(y_min - y_avg)){
          y_actual = y_min;
        }else if(y_min == 0){
          y_actual = y_max;
        }

        // get set wrt to real y
        var _normalized_array = [];
        singular_coordinates.each(function(coordinate, index){
          if(coordinate.indexOf(y_actual) != -1){
            _normalized_array.push(coordinate);
          }
        });

        // get x coordinates
        var _x_coordinates = [];
        _normalized_array.each(function(coordinate, index){
          _x_coordinates.push(Number(coordinate.split(',')[0]));
        });

        // get x max and min
        var _min_x_coordinatess = Math.min.apply(null, _x_coordinates);
        var _max_x_coordinatess = Math.max.apply(null, _x_coordinates);

        // get x real
        var x_actual;
        if(x_avg < _max_x_coordinatess && x_avg > _min_x_coordinatess){
          x_actual = x_avg;
        }else if(x_avg < _min_x_coordinatess){
          x_actual = _min_x_coordinatess;
        }else if(x_avg > _max_x_coordinatess){
          x_actual = _max_x_coordinatess;
        }

        return {x: x_actual, y: y_actual};
      }

      this.getMinMaxNodesForRow = function(nodes_arr){
          var nodes_obj = {}, editor = this;
          var min_max_nodes_arr = [];

          jQuery.each(nodes_arr,function(i,e){
            var index = editor.getRIndex(e);
            if(!nodes_obj.hasOwnProperty(index)){
              nodes_obj[index] = [];
            }
            nodes_obj[index].push(editor.getCIndex(e));
          });

          for(var key in nodes_obj){
            var min = Math.min.apply(null, nodes_obj[key]);
            var max = Math.max.apply(null, nodes_obj[key]);

            if(min == max){
              min_max_nodes_arr.push('C'+max+'R'+key)
            }else{
              min_max_nodes_arr.push('C'+min+'R'+key);
              min_max_nodes_arr.push('C'+max+'R'+key); 
            }
          }

          return min_max_nodes_arr;
      };

      this.getMinMaxNodes = function(nodes_arr){
          var nodes_obj = {}, editor = this;
          var min_max_nodes_arr = [];

          jQuery.each(nodes_arr,function(i,e){
            var index = editor.getCIndex(e);
            if(!nodes_obj.hasOwnProperty(index)){
              nodes_obj[index] = [];
            }
            nodes_obj[index].push(editor.getRIndex(e));
          });

          for(var key in nodes_obj){
            var min = Math.min.apply(null, nodes_obj[key]);
            var max = Math.max.apply(null, nodes_obj[key]);

            if(min == max){
              min_max_nodes_arr.push('C'+key+'R'+max)
            }else{
              min_max_nodes_arr.push('C'+key+'R'+min);
              min_max_nodes_arr.push('C'+key+'R'+max); 
            }
          }

          return editor.getMinMaxNodesForRow(min_max_nodes_arr);
      };
     
      this.getdAttrForConnection = function(d){
          var editor = this;
          if(d.source.x == d.target.x || d.source.y == d.target.y){
             var x_ordinate = (d.target.x - d.source.x - editor.nodeWidth)/2, y_ordinate = editor.nodeHeight/2;
             if(d.arrow_type){                
                x_ordinate = editor.rectWidth/2 + editor.imgWidth;
                y_ordinate = (d.target.y - d.source.y - editor.nodeHeight)/2;
                return "M"+ x_ordinate +", 0 L" + x_ordinate + ", " + (2 * y_ordinate); 
             }
             return "M0, " + y_ordinate + " L" + (2 * x_ordinate) + ", "+ y_ordinate;
          }
          else{ 
            //Step nodes
            var arr = d.stepNodes,
            temp_arr = [], buffer_str = "", final_arr = [];
            temp_arr.push(d.source.id);
            temp_arr = temp_arr.concat(arr);            
            temp_arr.push(d.target.id);                      
            final_arr = editor.getMinMaxNodes(temp_arr);   
            editor.prevStepNodeXY = {};
            for(var i = 0; i <= final_arr.length-2; i++){
                var include_source = false, include_target = false, prev_node_id, dattrObj;
                if(i == 0)
                  include_source = true;                
                if(i == final_arr.length - 2)
                  include_target = true;                                     
                if(i != 0)
                  prev_node_id = final_arr[i - 1];
                
                buffer_str+= " " + editor.getDAttrForStepNodes(d, final_arr[i], final_arr[i+1], include_source, include_target, prev_node_id);                 
            }
            d.pathStr = buffer_str;
            return buffer_str;
          } 
      };   

      this.getLeftPositionForIcons = function(d){
        var editor = this;
        if(d.source.x != d.target.x && d.source.y != d.target.y){
          return editor.findMidpoint(d.pathStr).x + 'px';          
        }
        else{
          if(d.arrow_type)
            return editor.rectWidth/2 + editor.imgWidth + 'px';
          return (d.target.x - d.source.x - editor.nodeWidth)/2 + 'px';
        }
      };

      this.getTopPositionForIcons = function(d){
        var editor = this;
        if(d.source.x != d.target.x && d.source.y != d.target.y){
          return editor.findMidpoint(d.pathStr).y + 'px';                    
        }
        else{
          if(d.arrow_type)                
            return (d.target.y - d.source.y - editor.rectHeight)/2 + 'px';
          return editor.rectHeight/2 + 2 +  'px';
        }
      };

      this.drawNodesAndEdges = function(preserveGlobal){                  
          var editor = this, node_div, node_selection, svg, node_g, link_div, link_selection, link_g;
          if (!preserveGlobal) {
            d3.selectAll(".node").remove();
            d3.selectAll(".link").remove();
          }

          node_selection = editor.canvasContainer.selectAll(".node").data(editor.renderingNodes, function(d){ return d;});
          node_div = node_selection.enter().append("div");
          node_div.attr("class", "node").attr("id", function(d){ return d.id })
          .attr("id", function(d){ return d.id })
          .attr("data-wf_node", function(d){ return editor.grid[d.id].wf_node })
          .attr("data-stage_id", function(d){ return editor.grid[d.id].stage_id })
          .attr("data-label_id", function(d){ return editor.grid[d.id].label_id } )
          .attr("data-node-id", function(d) {
            if(window.IS_WORKFLOW_CLIENT_RENDER) { 
              return d.node_id;
            }
          })

          // TODO to be removed after canvas edit case
          .attr("data-new", function(d){ return d.is_new; })
          .attr("data-prev_stage_id", function(d){ if(d.block_type == "EVENT") return editor.grid[d.id].prev_stage_id; })
          .attr("data-next_node_id", function(d){ 
            var next_node_id = editor.grid[d.id].next_node_id;
            if(next_node_id != undefined)
                return next_node_id;
          }).attr("data-next_node_condition", function(d){              
            var condition_type = editor.grid[d.id].next_condition_type;                     
            if(condition_type != undefined) 
              return  condition_type;
          }).attr("data-prev_node_id", function(d){ if(editor.nodes.length > 1)return editor.grid[d.id].prev_node_id 
          }).attr("data-prev_node_condition", function(d){
            var condition_type = editor.grid[d.id].prev_condition_type;                     
            if(condition_type != undefined) 
              return  condition_type;
          }).style("left", function(d){ return d.x + "px"}).style("top", function(d){ return d.y + "px"}).
          attr("block-type", function(d){return d.block_type}),
          
          node_div.append('span').attr('class', function(d){
            if (d.block_type === 'ORCHESTRATION' && !d.is_new){
              return "wf-icon wf-app-icon "+d.app_name;
            }
            else {
                return (editor.getNodeInfo[d.block_type] || { icon_class: `wf-icon ficon-wf-${d.block_type.toLowerCase()}` }).icon_class;
            }
          })
          if((wfStatus == workflowStatusList["draft"] || workflow_state == "" && !window.isSoftDeleted)){
            node_div.append('button')
            .attr('title', translate("clone"))
            .attr('class', function(d) {
              return !window.isLoop && (d.block_type === 'SCHEDULE' || ('C2R1' == d.id && 'schedule' == workflow_type) || (workflow_module == 'alert' && d.block_type == 'EVENT') || (window.isWaasBasedAssetWorkflow && d.block_type=='EVENT')) ? 'hide' : 'btn btn-mini copy-node-btn tooltip' })
            .html('<i class="ficon-copy"></i>')
          }
          node_div.append('div').attr('class', 'node-text')
          .append('div').append('p')
          .attr('data-original-title', function(d){ return editor.getNodeText(d) })
          .attr('data-iterate-on', d => (window.isLoop && d.block_type === 'FOR_LOOP') && I18n.t('js_translations.workflows.loop.config.iterate_on') || null)
          .attr('prefix-id', function(d){
            if (d.label_id !== undefined && WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP[d.block_type] !== undefined){
              return WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP[d.block_type]+d.label_id;
            }
          })
          .text(function(d){ return editor.getNodeText(d) })
          .attr('class', function(d) {
            if (window.isLoop && d.block_type === 'FOR_LOOP') {
              return 'tooltip';
            }
            const $elem = jQuery(this);
            if (editor.shouldShowTooltip($elem.ellipsis({ lines: 2 }))) {
                return 'tooltip';
            }
            return null;  // Must return a string; undefined/null makes D3 remove the class attribute.
          })
          node_selection.exit().remove();

          link_selection =  editor.canvasContainer.selectAll(".link").data(editor.edges, function(d){ return d; });
          link_div = link_selection.enter().append("div");          
          link_div.attr("class", function(d){ 
            var cls = "link";
            if(d.arrow_type) {
              cls += (d.source.block_type === "CONDITION") ? " down condition" : " down";
              if(d.source.has_down_connection === -1) {
                  cls += " error-connection-div";
              }
              return cls;
            }

            if(d.source.has_connection === -1) {
                cls += " error-connection-div";
            }

            return cls;
          }).attr("id", function(d){
              if(d.arrow_type)
                return d.source.id + "VLink";
              return d.source.id + "HLink";                              
          })
          .attr("target", function(d){
              return d.target && d.target.wf_node;                              
          })
          .style("left", function(d){ 
              if(d.arrow_type){
                if(d.is_L_connection)
                  return d.source.x + "px";
                return d.source.x + "px";
              }
              else if(d.is_L_connection)
                return d.source.x + editor.nodeWidth + "px";
              return d.source.x + editor.nodeWidth + "px";
          }).style("top", function(d){ 
              if(d.arrow_type)
                return d.source.y + editor.nodeHeight + "px";
              else if(d.is_L_connection)
                return d.source.y  + "px";
              return d.source.y + "px";
          });
          link_g = link_div.append("svg").attr("width", function(d){                     
            if(d.source.x == d.target.x || d.source.y == d.target.y){
              if(d.arrow_type)
                return editor.nodeWidth;                                             
              else
                return d.target.x - d.source.x - editor.nodeWidth;   
            }
            else{
              //L shape              
              return d.target.x - d.source.x + editor.nodeWidth + 4;                            
            }
          }).attr("height", function(d){
              if(d.source.x == d.target.x || d.source.y == d.target.y){
                if(d.arrow_type)
                  return d.target.y - d.source.y - editor.nodeHeight;
                else
                  return editor.nodeHeight;
              }
              else{
                return d.target.y - d.source.y + editor.nodeHeight/2 + 4;
              }
          }).append("g")

          link_g.append("path").attr("stroke", "grey")
          .attr("class", function(d){            
            if(d.source.has_connection == -1 && !d.arrow_type)
              return "connection hide";
            else if(d.source.has_down_connection == -1 && d.arrow_type)
              return "connection hide";
            else
              return "connection";          
          }).attr("d", function(d){
             return editor.getdAttrForConnection(d);
          });

          link_g.append("path").attr("stroke", "#fc3c2d")
          .attr("class", function(d){            
            if(d.source.has_connection == -1 && !d.arrow_type)
              return "error-connection";
            else if(d.source.has_down_connection == -1 && d.arrow_type)
              return "error-connection";
            else
              return "error-connection hide";          
          }).attr("d", function(d){             
              return editor.getdAttrForConnection(d);            
          });

          link_div.append('div')
                                .style('left',function(d){ return editor.getLeftPositionForIcons(d) })
                                .style("top", function(d){ return editor.getTopPositionForIcons(d) })
          .append('span').attr("class", "hide add-img rounded-add-icon");

          link_div.select('div').append('span').attr("class", "hide reject-img rounded-minus-icon");
          link_div.select('div').append('span').attr("class", function(d){
            if(d.source.has_connection == -1 && !d.arrow_type)
              return "circle hide";
            else if(d.source.has_down_connection == -1 && d.arrow_type)
              return "circle hide";
            else
              return "circle"; 
          });

          link_div.append("div").attr("class", "yes-no-toggle").html(function(d){
              if(d.hasOwnProperty("if_yes")) {
                  var text;
                  if(d.source.block_type == "CONDITION") {
                      text = d.if_yes ? translate("plain_yes") : translate("plain_no");
                  } else {
                      text = d.if_yes ? translate("approved") : translate("rejected");
                  }
                  return "<span>" + text + "</span>";
              }
          });

          link_div.append('span').attr('class',function(d){            
            var cls;
            if(d.source.x != d.target.x && d.source.y != d.target.y){                
              if(d.target.right_arrow)
                cls = "ficon-arrow-right-3 arrow arr-right";
              else
                cls = "ficon-arrow-right-3 arrow";
              if((d.source.has_connection == -1 && !d.arrow_type) || (d.source.has_down_connection == -1 && d.arrow_type))
                cls+= " arrow-error";               
              return cls;  
            }            
            else{
              if(d.arrow_type)
                cls =  "ficon-arrow-right-3 arrow";
              else
                cls = "ficon-arrow-right-3 arrow arr-right";
              if((d.source.has_connection == -1 && !d.arrow_type) || (d.source.has_down_connection == -1 && d.arrow_type))
                cls+= " arrow-error";               
              return cls;              
            }
          }).style("left", function(d){
            if(d.source.x != d.target.x && d.source.y != d.target.y){
              if(d.target.right_arrow)                
                return d.final_x - editor.nodeWidth/2 - editor.imgWidth/2 - 6 + 'px';
              else
                return d.final_x + 2 + 'px';
            }
            else{
              var svgW = this.parentElement.clientWidth,
                  arrW = editor.arrowWidth;

              if(d.arrow_type)
                return svgW/2 + arrW + 'px';
              return svgW - arrW/2 + 'px';                                                 
            } 
          }).style("top", function(d){
            if(d.source.x != d.target.x && d.source.y != d.target.y){
              if(d.target.right_arrow)
                return d.final_y - 4 + 'px';
              else
                return d.final_y - (editor.nodeHeight/2) - 2 + 'px';
            }
            else{
              var svgH = this.parentElement.clientHeight,
                  arrH = editor.arrowHeight;

              if(d.arrow_type)
                return svgH - arrH/2 + 'px';
              return svgH/2 - arrH/2 + 'px';                          
            } 
          });

          d3.selectAll(".error-connection-div").append('div')
          .attr('title', function(d){
            if(d.source.type == "approval" || d.source.type === "orchestration"){
              if(Object.keys(d.source.target).length == 2){
                  function getText(flag) {
                      if(d.source.type == "approval") {
                          return flag === 1 ? translate('approval_warning_delete_rejected') : translate('approval_warning_delete_approved');
                      } else if(_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, d.source.type)) {
                          return flag === 1 ? translate('custom_action_app_warning_delete_failure') : translate('custom_action_app_warning_delete_success');
                      }
                  }
                var text = !d.arrow_type ? getText(1) : getText(0);
                return '<div class="text-left">' + text + '</div>';
              }
              else
                return '<div class="text-left">'+ translate('approval_warning_delete_msg') + '</div>';
            }
            else
              return translate('node_error_msg')
          })
          .attr('data-html', 'true')
          .attr("class", function(d){
            if((d.source.has_connection == -1 && !d.arrow_type)||(d.source.has_down_connection == -1 && d.arrow_type)){
              if(_.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, d.source.type)){
                editor.rejected_link_ids.push(d.source.id + (!d.arrow_type ? 'V' : 'H') + 'Link');
                
                var d_nodes = editor.getConnectedNodes(d.source.id, !d.arrow_type);
                for(var i = 0; i < d_nodes.length; i++){
                  editor.rejected_node_ids.push(d_nodes[i]);
                }
                return "error-img tooltip small";
              }
              else
                return "error-img tooltip";
            }
            else
              return "error-img tooltip hide"; 
          }).style('left',function(d){ return editor.getLeftPositionForIcons(d) })
            .style("top", function(d){ return editor.getTopPositionForIcons(d) })
            .html(function(d){
              if(_.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, d.source.type))
                return '<span>'+ translate("warning") +'</span>';
              else
                return '<span>'+ translate("error") +'</span>';
            });                      
          
          // For animation
          editor.applyAnimation();

          link_selection.exit().remove();        

          // Show rejected nodes
          if(editor.rejected_node_ids.length != 0){
            jQuery.each(editor.rejected_node_ids, function(){
              editor.jcanvasContainer.find('#'+this).addClass('rejected-node');
            });
          }
          editor.rejected_node_ids = [];

          // Show rejected links delete icon
          if(editor.rejected_link_ids.length != 0){
            jQuery.each(editor.rejected_link_ids, function(){
              editor.jcanvasContainer.find('#'+this).addClass('rejected-link').find('.circle').hide()
                .after('<span class="reject-img rounded-minus-icon delete-node tooltip" data-original-title="'+translate("delete_node")+'"></span>')
                .end().find('.yes-no-toggle').addClass('muted');
            });
          }
          editor.rejected_link_ids = [];        

          if (!preserveGlobal) {
            // Update Minimap
            if((editor.jcanvasContainer.width() > editor.jstage.width()*2) || editor.jcanvasContainer.height() > editor.jstage.height()*3)
              editor.jcanvasContainer.minimap({
                remove_elm_list: '.dummy-link, .node-text > div, .link',
                remove_attr_from: '.node',
                remove_attr_list: 'id data-wf_node data-prev_node_id data-next_node_id data-stage_id data-prev_node_condition data-new'
              });
            else
              editor.jcanvasContainer.minimap({destroy : true});
          }

          if ((window.isSubflow || window.isLoop) && editor.wfSubflowGrid) {
            editor.wfSubflowGrid.refreshGrid();
          }
      };

      this.shouldShowTooltip = function(elem) {
        $ellip = elem.find('.ellip')
        if($ellip){
          const prefixID = $ellip.closest('p').attr('prefix-id');
          const ellipsisThreshold = prefixID ? 108 : 138;
          return ($ellip.find('> span:first-child').width() > ellipsisThreshold);
        }
        return null;
      };

      this.adjustCanvasLayout = function(max_x, max_y){
        var editor = this,
        layout_height = 750;
        height = Math.max(max_y + 200, layout_height);      
        this.jcanvasContainer.width(max_x + 200 + jQuery(window).width()/2).height(height + jQuery(window).height()/2);
      };

      this.setMaxRowsAndColumns = function()
      {
        var max_x = 0, max_y = 0, editor = this;
        for(var i = 0; i < editor.nodes.length; i++){
              var node = editor.nodes[i];
              if(node.x > max_x)
              {
                  max_x = node.x;
              }
              if(node.y > max_y)
              {
                  max_y = node.y;
              }
        }
        editor.maxRows =  Math.ceil(max_y/editor.heightInterval);
        editor.maxCols = Math.ceil(max_x/editor.widthInterval);
        this.adjustCanvasLayout(max_x, max_y);
      };

      this.getPrevPossibleColId = function(id){        
        var editor = this, cell_id,        
        col = editor.getCIndex(id) - 1,
        row = editor.getRIndex(id),              
        cell_id = "C" + col + "R" + row;
        for(var i = col; i <= 1; i--)
        {            
            if(editor.grid["C"+ i + "R" + row].node_present){
              cell_id = "C"+ i + "R" + row;
              break;             
            }              
        }               
        return cell_id;
      };

      this.getPrevPossibleRowId = function(id){
        var editor = this,        
        col = editor.getCIndex(id),
        row = editor.getRIndex(id) - 1, 
        cell_id = "C" + editor.getCIndex(id) + "R" + row;
        for(var i = row; i <= 1; i--)
        {            
            if(editor.grid["C"+ col + "R" + i].node_present){
              cell_id =  "C"+ col + "R" + i;
              break;             
            }              
        }        
        return cell_id;
      };

      this.getNextPossibleColId = function(id){        
        var editor = this, cell_id,        
        col = editor.getCIndex(id) + 1,
        row = editor.getRIndex(id),              
        cell_id = "C" + col + "R" + row;
        for(var i = col; i <= editor.maxCols; i++)
        {            
            if(editor.grid["C"+ i + "R" + row].node_present){
              cell_id = "C"+ i + "R" + row;
              break;             
            }              
        }               
        return cell_id;
      };

      this.getNextPossibleRowId = function(id){
        var editor = this,        
        col = editor.getCIndex(id),
        row = editor.getRIndex(id) + 1, 
        cell_id = "C" + editor.getCIndex(id) + "R" + row;
        for(var i = row; i <= editor.maxRows; i++)
        {            
            if(editor.grid["C"+ col + "R" + i].node_present){
              cell_id =  "C"+ col + "R" + i;
              break;             
            }              
        }        
        return cell_id;
      };
      
      this.getCIndex = function(node){
        var _regex = /C(\d+)R(\d+)/;
        return parseInt(_regex.exec(node)[1]);
      };

      this.getRIndex = function(node){
        var _regex = /C(\d+)R(\d+)/;
        return parseInt(_regex.exec(node)[2]);
      };

      this.getPrevRowId = function(id){                       
        return "C" + this.getCIndex(id) + "R" + (this.getRIndex(id) - 1);        
      };

      this.getPrevColId = function(id){                                  
        return "C" + (this.getCIndex(id) - 1) + "R" + this.getRIndex(id); 
      };     

      this.getNextRowId = function(id){
        return "C" + this.getCIndex(id) + "R" + (this.getRIndex(id) + 1);        
      };

      this.getNextColId = function(id){
        return "C" + (this.getCIndex(id) + 1) + "R" + this.getRIndex(id); 
      }

      this.isMaxColReached = function(node_id){
        return this.getCIndex(node_id) > this.maxCols; 
      };

      this.isMaxRowReached = function(node_id){             
        return this.getRIndex(node_id) > this.maxRows;
      };

      this.isActionNode = function(node) { return node.block_type === "ACTION"; };

      this.isApprovalAction = function(node){ return this.isActionNode(node) && node.type === "approval"; };

      this.isTaskApprovalAction = function(node) {
        //it checks for approval action node in task workflow
        return this.isApprovalAction(node) && workflow_module == "task";
      }

      this.isOrchestration = function(node) { return node.block_type === 'ORCHESTRATION' && node.type === 'orchestration' };

      this.isWebreqestNode = function(node) { return node.block_type === 'WEBREQUEST' && node.type === 'webrequest' };

      this.isTimerNode = function(node) { return node.block_type === 'TIMER' && node.type === 'timer' };

      this.isSpecialNode = function(node) { return this.isApprovalAction(node) || this.isOrchestration(node) || this.isWebreqestNode(node) || this.isTimerNode(node); }

      this.supportsTwoTargets = function(node){
          return (node.block_type === "CONDITION" || (this.isApprovalAction(node) && workflow_module!="task") );
      };

      this.isNodeHavingTwoTargets = function(node){
        return node.block_type === "CONDITION" || (this.isApprovalAction(node) && typeof node.target !== "string")
      };

      this.setBranchingAppNodeAttributes = function(grid_id, is_insertion_node, condition_type){
          var app_node;
          function setBranching(app_node_id) {
              var grid_app_node = workflowEditor.grid[app_node_id];
              app_node = jQuery.grep(workflowEditor.nodes, function (obj) { return app_node_id === obj.id; })[0];
              grid_app_node.branching = app_node.branching = true;
          }
          if(is_insertion_node){
              setBranching(grid_id);  // update 'branching' attribute on self (current app node that is being inserted)
              app_node.target = (condition_type === 0) ? { 0: app_node.target } : { 1: app_node.target };

              window.workflowEditor.createAndUpdateGridWithNodePositions();
              window.workflowEditor.createEdgesFromNodes();
              window.workflowEditor.drawNodesAndEdges();
          } else {
              // update 'branching' attribute on the previous app node
              var prev_app_node_id = workflowEditor.grid[grid_id].prev_connected_id;
              setBranching(prev_app_node_id);
          }
      };

      this.setSpecialNodeAttributes = function(dropped_ele_grid_id, hidden_stage_id, approval_action_wfnode, is_insertion_node, condition_type){        
        var editor = this;        
        if(!is_insertion_node){
          editor.grid[dropped_ele_grid_id].prev_node_id = hidden_stage_id;
          editor.grid[dropped_ele_grid_id].stage_id = hidden_stage_id;
          jQuery("#" + dropped_ele_grid_id).attr("data-prev_node_id", hidden_stage_id);
          jQuery("#" + dropped_ele_grid_id).attr("data-stage_id", hidden_stage_id);   
        }                       
        editor.setAttributesForApprovalNode(dropped_ele_grid_id, hidden_stage_id, approval_action_wfnode, is_insertion_node, condition_type);     
      };

      this.removeApprovalAttributes = function(grid_id, hidden_event_wf_node, flow){                
        var editor = this, approval_node_id = editor.grid[grid_id].prev_connected_id;       
        _.each(editor.clonednodes, function(obj, index){
            if(obj.wf_node == hidden_event_wf_node)              
              editor.clonednodes.splice(index, 1);            
            if(obj.id == approval_node_id)
              approval_node = obj;
        });
        
        delete editor.grid[hidden_event_wf_node];
        if(flow == "prev"){
            delete approval_node.hidden_stage_id;  
            delete editor.grid[approval_node_id].hidden_stage_id;
        }                
      };

      this.setAttributesForApprovalNode = function(dropped_ele_grid_id, hidden_stage_id, approval_action_wfnode, is_insertion_node, condition_type){                        
          var editor = this;
          var approval_node = _.find(window.workflowEditor.nodes, function(obj){
              return obj.wf_node == approval_action_wfnode;
          });          
          approval_node.hidden_stage_id = hidden_stage_id;
          editor.grid[approval_node.id].hidden_stage_id = hidden_stage_id;
          if(is_insertion_node && !_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, approval_node.type)){
            if(condition_type == 2){
              approval_node.target = { 0: approval_node.target };
            }
            else if(condition_type == 0){
              approval_node.target = { 0: approval_node.target };
            }
            else{
              approval_node.target = { 1: approval_node.target };
            }              
          }
      };

      this.removeBranchingAppNodeAttributes = function(grid_id){ // remove 'branching' attribute from previous app node
          var editor = this;
          function removeBranching(app_node_id){
              var grid_app_node = workflowEditor.grid[app_node_id];
              var app_node = jQuery.grep(workflowEditor.nodes, function (obj) { return app_node_id === obj.id; })[0];
              delete grid_app_node.branching;
              delete app_node.branching;
          }
          var prev_app_node_id = editor.grid[grid_id].prev_connected_id; // current node's previous is app node
          removeBranching(prev_app_node_id);
      };

      this.handleTargetForNodes = function(prev_node, new_node_obj, increase_width){              
        var editor = this;
        function handleNewNode(is_target_already_defined){          
          if(editor.supportsTwoTargets(prev_node))
          {
            if(increase_width){
              if(is_target_already_defined)
                prev_node.target[1] = new_node_obj.id;
              else
                prev_node.target = {1 : new_node_obj.id};
            }
            else{
              if(is_target_already_defined)
                prev_node.target[0] = new_node_obj.id;
              else
                prev_node.target = {0 : new_node_obj.id};
            } 

            //Approval action before event should behave like a normal action(leaf node)
            if((_.include(WORKFLOW_CONSTANTS.LEAF_NODES,prev_node.block_type)) && new_node_obj.block_type == "EVENT")
              prev_node.target = new_node_obj.id;
          }
          else
            prev_node.target = new_node_obj.id; 
          new_node_obj.target = null; 
        }       

        if(prev_node && prev_node.target){   
           //Insertion case                                                  
           if(editor.isNodeHavingTwoTargets(prev_node)){            
              if(prev_node.target[1] == undefined && increase_width || prev_node.target[0] == undefined && !increase_width)
                handleNewNode(true);
              else{                  
                if(increase_width){                
                  if(!editor.supportsTwoTargets(new_node_obj)){                    
                    new_node_obj.target = prev_node.target[1];
                  }
                  else{                                                      
                      if(new_node_obj.is_direction_changed)
                        new_node_obj.target = {0 : prev_node.target[1]};              
                      else
                        new_node_obj.target = {1 : prev_node.target[1]};              
                  }
                  prev_node.target[1] = new_node_obj.id;  
                }
                else{
                  if(!editor.supportsTwoTargets(new_node_obj)){                    
                    new_node_obj.target = prev_node.target[0];
                  }
                  else{                   
                      if(new_node_obj.is_direction_changed)
                        new_node_obj.target = {1 : prev_node.target[0]};
                      else
                        new_node_obj.target = {0 : prev_node.target[0]};
                  }
                  prev_node.target[0] = new_node_obj.id;
                }
              }                
           }
           else{                                       
              if(!editor.supportsTwoTargets(new_node_obj)){                
                new_node_obj.target = prev_node.target;                
              }                  
              else{
                  if(increase_width){                     
                      if(new_node_obj.is_direction_changed)
                        new_node_obj.target = {0 : prev_node.target};                 
                      else
                        new_node_obj.target = {1 : prev_node.target};                 
                  }
                  else{                   
                      if(new_node_obj.is_direction_changed)
                        new_node_obj.target = {1 : prev_node.target};                 
                      else
                        new_node_obj.target = {0 : prev_node.target};                 
                  }  
              }              
              prev_node.target = new_node_obj.id; 
           }              
        }
        else{
          handleNewNode(); 
        }
      };

      this.getAllNodesBetweenSourceAndTarget = function(final_obj, ignore_L_nodes){
        var editor = this, source_id = final_obj.source.id,
        target_id = final_obj.target.id, final_arr = [],
        sourceCIndex = editor.getCIndex(source_id),
        targetCIndex = editor.getCIndex(target_id),
        sourceRIndex = editor.getRIndex(source_id),
        targetRIndex = editor.getRIndex(target_id);

        if(!final_obj.is_L_connection){
           if(final_obj.arrow_type)
           {            
             if(targetRIndex - sourceRIndex > 1){
                for(var i = sourceRIndex + 1; i < targetRIndex; i++){
                  final_arr.push("C"+ sourceCIndex + "R"+ i);
                }
             } 
           }
           else{
            if(targetCIndex - sourceCIndex > 1){
                for(var i = sourceCIndex + 1; i < targetCIndex; i++){
                  final_arr.push("C"+ i + "R"+ sourceRIndex);
                }
             } 
           }
        }  
        else if(!ignore_L_nodes && final_obj.is_L_connection){
          final_arr = final_obj.stepNodes;
        }    

        return final_arr;   
      };

      this.resetBlockedNodesInGrid = function(final_obj, ignore_L_nodes){
        var editor = this,
        arr = this.getAllNodesBetweenSourceAndTarget(final_obj, ignore_L_nodes), arr_length = arr.length;
        if(arr_length != 0){
          for(var i = 0; i < arr_length; i++){
            editor.grid[arr[i]].node_blocked = false;
          }   
        }            
      };

      this.updateBlockedNodesInGrid = function(final_obj, ignore_L_nodes){        
        var editor = this,        
        arr = this.getAllNodesBetweenSourceAndTarget(final_obj, ignore_L_nodes), arr_length = arr.length;
        if(arr_length != 0){
          for(var i = 0; i < arr_length; i++){            
            editor.grid[arr[i]].node_blocked = true;
          }   
        }            
      };

      this.getMatrixArr = function(minRows, maxRows, minCols, maxCols){
        var matrixArr = [];
        for(var i = minRows; i <= maxRows; i++){
          for(var j = minCols; j <= maxCols; j++){                          
            matrixArr.push("C"+ j+ "R"+ i);
          }
        }       
        return matrixArr;
      };

      this.handleArrowTypesAndDirectionChanges = function(edge_obj){
        var editor = this,
          source_id = edge_obj.source.id,        
          is_action_or_event = !editor.isNodeHavingTwoTargets(edge_obj.source),
          step_nodes = edge_obj.stepNodes || [];             
        if(step_nodes.length != 0){
            var first_id = step_nodes[0],
            second_id = step_nodes[1] || edge_obj.target.id;
          
            if(editor.getCIndex(source_id) == editor.getCIndex(first_id)){
              if(is_action_or_event){
                edge_obj.source.has_down_connection = edge_obj.source.has_connection || edge_obj.source.has_down_connection;
                delete edge_obj.source.has_connection;
              }              
              edge_obj.arrow_type = "down";
            }
            else{
              if(is_action_or_event){
                edge_obj.source.has_connection = edge_obj.source.has_connection || edge_obj.source.has_down_connection;
                delete edge_obj.source.has_down_connection;
              }
              delete edge_obj.arrow_type;
            }                          
            
            if((editor.getCIndex(source_id) == editor.getCIndex(first_id) && editor.getCIndex(first_id) != editor.getCIndex(second_id)) || 
              (editor.getRIndex(source_id) == editor.getRIndex(first_id) && editor.getRIndex(first_id) != editor.getRIndex(second_id))){
                // In this edge, next new node is informed that direction is going to change. Corresponding handling is done in handling target
                edge_obj.stepDirectionChanged = true;
            }

            edge_obj.domID = edge_obj.arrow_type ? source_id + "VLink" : source_id + "HLink";   
        }
               
      };

      this.createEdgesFromNodes = function(){  
          var editor = this;
          editor.renderingNodes = _.filter(editor.nodes, function(obj){
            return !obj.hasOwnProperty("visible") || obj.visible != 0;
          });                  
          nodes = _.sortBy(editor.renderingNodes, "id");
          editor.edges = [];
          editor.edgesHash = {};
          function createEdges(source, target, for_down_connection){              
              var final_obj = {source: source, target: target, id: source.id + "_" + target.id};  
              var source_id = source.id;
              if(for_down_connection) {
                final_obj.arrow_type = "down";               
                final_obj.is_down_connection = true;
              }
              if(source.x != target.x && source.y != target.y)
                final_obj.is_L_connection = true;                                
              if(editor.isNodeHavingTwoTargets(source)){                  
                final_obj.if_yes = !for_down_connection;
              }                                                          
              editor.edges.push(final_obj);
              editor.resetBlockedNodesInGrid(final_obj, true);
              editor.updateBlockedNodesInGrid(final_obj, true);                             
              final_obj.domID = final_obj.arrow_type ? source.id + "VLink" : source.id + "HLink";
              final_obj.lineNodes = editor.getAllNodesBetweenSourceAndTarget(final_obj);
              editor.edgesHash[final_obj.domID] = final_obj;
          }             

          function pushTargets(source){                        
            var final_obj = {}, target_obj, for_down_connection = false, targetCIndex, targetRIndex,
            sourceRIndex = editor.getRIndex(source.id), sourceCindex = editor.getCIndex(source.id);                                               
          
            source.has_connection = 0;
            source.has_down_connection = 0;         
            if(source.target != undefined && source.target != null){                                 

              if(!editor.isNodeHavingTwoTargets(source)){                
                  target_obj = _.find(nodes, function(obj){ return obj.id == source.target});                                    
                  targetRIndex = editor.getRIndex(target_obj.id);
                  targetCIndex = editor.getCIndex(target_obj.id);
                  
                if(_.include(WORKFLOW_CONSTANTS.SINGLE_TARGET_NODES, source.block_type) && target_obj.block_type == "EVENT"){
                    if(sourceRIndex == targetRIndex){
                      source.has_connection = -1; 
                      source.has_down_connection = 0;  
                    }
                    else{
                      source.has_down_connection = -1, 
                      source.has_connection = 0;  
                    }                                                                                            
                  }
                  else{
                    if(sourceRIndex == targetRIndex){
                      source.has_connection = 1;
                      source.has_down_connection = 0;
                    }
                    else{
                      source.has_connection = 0;  
                      source.has_down_connection = 1;
                    }                                                
                  }                  
                  
                  if(editor.hasDownConnection(source)){
                    for_down_connection = true;
                  }
                  createEdges(source, target_obj, for_down_connection);                                                                              
              }                                         
              else{
                if(source.target[0] != null){
                  target_obj = _.find(nodes, function(obj){ return obj.id == source.target[0]});                  
                  source.has_down_connection = 1;
                  if(target_obj.block_type == "EVENT" && (source.block_type == "CONDITION" || ((_.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, source.type)) && source.hidden_stage_id))) {
                      source.has_down_connection = -1;
                  }
                  createEdges(source, target_obj, true);                  
                }
                if(source.target[1] != null){
                  target_obj = _.find(nodes, function(obj){ return obj.id == source.target[1]});
                  source.has_connection = 1;
                  if(target_obj.block_type == "EVENT"  && (source.block_type == "CONDITION" || ((_.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, source.type)) && source.hidden_stage_id))) {
                      source.has_connection = -1;
                  }
                  createEdges(source, target_obj);
                }                                                        
              }
            }
          }         

          jQuery(nodes).each(function(index, node){                              
                pushTargets(node);
          });   

          var L_Edges_Arr = _.filter(editor.edges, function(obj){
              return obj.is_L_connection == true;               
          });          
          
          // Lengthy L nodes fix 4. The L edges are sorted in a way that, the first possible path b/w source and target nodes is the connecting path.
          // Key fix.
          L_Edges_Arr = L_Edges_Arr.sort(function (edge1, edge2) {
            
            // precedence: Columns from right, Rows from top
            if(+edge2.source.c < +edge1.source.c) return -1;
            if(+edge2.source.c > +edge1.source.c) return 1;

            if(+edge1.source.r < +edge2.source.r) return -1;
            if(+edge1.source.r > +edge2.source.r) return 1;

            // If it reaches here, the edges are from same source. Then, yes path is drawn first.
            if(edge1.if_yes) return -1;

            return 0;
          });

          jQuery(L_Edges_Arr).each(function(index, edge_obj){                            
              editor.assignPaths(edge_obj);   
              editor.handleArrowTypesAndDirectionChanges(edge_obj);                                    
          });          
      };

      this.updateIdsToNodes = function(){
          var editor = this;
          for(var i = 0; i < editor.nodes.length; i++){
              var item = editor.nodes[i];
              //To handle inconsistency during edit case
              if(item.x > 0 && item.y > 0){
                  item.x = Number(item.x);
                  item.y = Number(item.y);
                  item.id = editor.generateUniqueId(item.x, item.y);
              }              
          }
      };

      this.getXandY = function(col_number, row_number){
        var editor = this, x = 100, y = 100;
        x = (col_number -1) * editor.widthInterval + x;
        y = (row_number -1) * editor.heightInterval + y;
        return { x : x, y: y};
      };

      this.generateUniqueId = function(x, y){
          var editor = this, start_left = 100, start_top = 100,
          cr_obj = editor.getCandR(x, y);
          return "C"+ cr_obj.c + "R" + cr_obj.r;
      };

      this.getCandR = function(x, y){
          var editor = this, start_left = 100, start_top = 100,
          col_number = Math.ceil(x/editor.widthInterval), row_number = Math.ceil(y/editor.heightInterval);
          return { c : col_number, r: row_number};
      };     

      this.createAndUpdateGridWithNodePositions = function(shouldValidate, options){             
         var editor = this;
         let nodeRange = {};

         for(var i = 1; i <= editor.maxRows; i++){
            for(var j = 1; j <= editor.maxCols; j++){                          
              editor.grid["C"+ j+ "R"+ i] = {node_present: false, has_connection: 0, has_down_connection: 0, prev_connected_id : "", target: null, node_blocked: false}; 
            }
         }
         if(shouldValidate) window.gridValidator.resetState();
          for(var i = 0; i < editor.nodes.length; i++){
              var node = editor.nodes[i];
              
            if(shouldValidate) window.gridValidator.validateNodePositions(node);
            var grid_obj = {};                                        
            
            if(node.id){
              grid_obj = editor.grid[node.id];
              grid_obj.node_present = true;  
              grid_obj.node_blocked = true;  
              grid_obj.has_connection = node.has_connection;
              grid_obj.has_down_connection = node.has_down_connection; 
              grid_obj.node_data = node;
            }
            else{
              editor.grid[node.wf_node] = {};
              grid_obj = editor.grid[node.wf_node];   
              grid_obj.visible = 0;
            }
            grid_obj.block_type = node.block_type;                        
            if(node.type){
              grid_obj.type = node.type;
            }
            if(node.branching) {
                grid_obj.branching = node.branching;
            }
            if(node.hidden_stage_id){
              grid_obj.hidden_stage_id = node.hidden_stage_id;
            }
            if (!node.wf_node){
              if (node.block_type == 'SCHEDULE') {
                editor.wf_node_count['EVENT']++;
              }
              editor.wf_node_count[node.block_type]++;
            }
            grid_obj.wf_node = node.wf_node || editor.wf_node_count[node.block_type];
            if (_.include(WORKFLOW_CONSTANTS.PREFIX_ID_NODES, node.block_type)){
               grid_obj.label_id = parseInt(grid_obj.wf_node) - WORKFLOW_CONSTANTS.PREFIX_ID_RANGE[node.block_type];
            }
            if(node.wf_node > editor.wf_node_count[node.block_type]){
              editor.wf_node_count[node.block_type] = node.wf_node;
            }
            if(node.block_type === 'SCHEDULE' && node.wf_node > editor.wf_node_count['EVENT']){
              editor.wf_node_count['EVENT'] = node.wf_node;
            }
            if (node.block_type === window.LOOP.NODE_TYPE && node.node_meta) {
              Object.entries(node.node_meta).forEach(([wfNode, wfNodeId]) => {
                const currentMax = nodeRange[wfNode] !== undefined ? nodeRange[wfNode] : 0;
                nodeRange[wfNode] = Math.max(currentMax, wfNodeId);
              });
              delete node.node_meta; // cleanup after processing
            }
          }
         if(shouldValidate) window.gridValidator.logValidationResult(options);
          editor.addPrevAndNextNodeInfoInGrid();

          Object.entries(nodeRange).forEach(([wfNode, wfNodeId]) => {
            const blockType = wfNode.toUpperCase();

            if (editor.wf_node_count[blockType] !== undefined && blockType !== 'EVENT') {
              if (wfNodeId > editor.wf_node_count[blockType]) {
                editor.wf_node_count[blockType] = wfNodeId;
              }
            }
          });
      };    

      this.addPrevAndNextNodeInfoInGrid = function(){
          var editor = this, prev_node;
          for(var node_id in editor.grid){
            if(editor.grid[node_id].node_present){
                var node = _.find(editor.nodes, function(obj){                        
                  return node_id == obj.id;
                });
                var target = node && node.target;
                if(target != null){
                  if(typeof target == "string"){
                    editor.grid[target].prev_connected_id = node_id;
                  }
                  else{
                    if(target[0]){
                      editor.grid[target[0]].prev_connected_id = node_id;
                    }
                    if(target[1]){
                      editor.grid[target[1]].prev_connected_id = node_id;
                    }
                  }
                }
                
                 var prev_connected_id = editor.grid[node_id].prev_connected_id,
                 grid_obj = editor.grid[node_id];
                 if(prev_connected_id){                
                    prev_node = editor.grid[prev_connected_id];

                    if(editor.isSpecialNode(prev_node))
                      grid_obj.prev_node_id = prev_node.hidden_stage_id || prev_node.wf_node;
                    else                                        
                      grid_obj.prev_node_id = prev_node.wf_node;

                    if(grid_obj.block_type != "EVENT"){                                              
                      if(editor.isSpecialNode(prev_node))
                        grid_obj.stage_id = prev_node.hidden_stage_id || prev_node.stage_id;                                              
                      else
                        grid_obj.stage_id = prev_node.stage_id;                      
                    }
                    else{                              
                        if(prev_node.hidden_stage_id)
                            grid_obj.prev_stage_id = prev_node.hidden_stage_id;
                        else
                            grid_obj.prev_stage_id = prev_node.stage_id;
                        grid_obj.stage_id = grid_obj.wf_node;
                    }

                    if( prev_node.block_type == "CONDITION"){
                      if(prev_node.target[0] == node_id){
                        grid_obj.prev_condition_type = 0;
                      }
                      else{
                        grid_obj.prev_condition_type = 1;
                      }
                    }

                    if(editor.isApprovalAction(prev_node)){
                        if(prev_node.target[0] == node_id)
                          grid_obj.prev_condition_type = 2;                 
                        else if(prev_node.target[1] == node_id)
                          grid_obj.prev_condition_type = 1; 
                    }
                    else if(editor.isOrchestration(prev_node) || editor.isWebreqestNode(prev_node) || editor.isTimerNode(prev_node)){
                      if(prev_node.target[0] == node_id){
                        grid_obj.prev_condition_type = 0;
                      }
                      else if(prev_node.target[1] == node_id){
                        grid_obj.prev_condition_type = 1;
                      }
                    }
                 }
                 else{
                    grid_obj.stage_id = grid_obj.wf_node;
                 }
                 node.stage_id = grid_obj.stage_id;
                 editor.grid[node_id].target = target;
             }
          }
      };

      this.getConnectedNodes = function(node_id, is_vertical){           
           var editor = this, connected_node_ids = [], target;
           if(editor.grid[node_id])
              target = editor.grid[node_id].target; // get target ids from grid obj

           function pushConnectedIds(target, ignore_vertical, source){
              var curr_length = connected_node_ids.length;              
              if(typeof target == "string"){ // has only one target id
                  if(ignore_vertical) // target is H node
                      editor.pushNodes(target, connected_node_ids, source); // push target into connected_node_ids if not already
                  else{
                    // target is V node and VLink is present
                    if(is_vertical && document.getElementById(node_id + "VLink") != null)                     
                        editor.pushNodes(target, connected_node_ids, source);
                    // target is H node and HLink is present
                    else if(!is_vertical && document.getElementById(node_id + "HLink") != null)                                      
                        editor.pushNodes(target, connected_node_ids, source);                    
                  }                           
              }
              else{ // has two targets
                  if(ignore_vertical){                                           
                    editor.pushNodes(target[0], connected_node_ids, source);
                    editor.pushNodes(target[1], connected_node_ids, source);                             
                  }
                  else{
                    // target is V node and VLink is present
                    if(is_vertical && document.getElementById(node_id + "VLink") != null)
                        editor.pushNodes(target[0], connected_node_ids, source);
                    // target is H node and HLink is present
                    else if(!is_vertical && document.getElementById(node_id + "HLink") != null)
                        editor.pushNodes(target[1], connected_node_ids, source);                      
                  }
              }
              // iterate all the pushed nodes and update targets
              for(var i = curr_length; i <= connected_node_ids.length; i++){
                // if the pushed node is present in grid and it has target
                if(editor.grid[connected_node_ids[i]] && editor.grid[connected_node_ids[i]].target != null){
                  pushConnectedIds(editor.grid[connected_node_ids[i]].target, true, connected_node_ids[i]);
                }
              }  
           }  
           if(target != null)
              pushConnectedIds(target, false, node_id); // call if targets are there
           return connected_node_ids;             
      };

      this.isCanvasValid = function(){
        if(this.jcanvasContainer.find('.error-connection-div').length){
          return false;
        }

         var editor = this, arr = [];
         for(var k in editor.grid){
            if((editor.grid[k].block_type == "EVENT" || editor.grid[k].block_type == "SCHEDULE" || _.include([window.SUBFLOW.NODES[0], 'FOR_LOOP', 'DO_WHILE_LOOP'], editor.grid[k].block_type)) && !editor.grid[k].hasOwnProperty("visible")){
              arr.push(k);
            }
         }         
         function validate(obj){
            var target = obj.target; 
            if(target == null) {
              return _.include(WORKFLOW_CONSTANTS.LEAF_NODES, obj.block_type)
            }
            else {              
              if(typeof target == "string")
                return validate(editor.grid[target]);              
              else{
                if(target[0] && target[1])
                  return validate(editor.grid[target[0]]) && validate(editor.grid[target[1]]);
                else if(target[0] && !target[1])
                  return validate(editor.grid[target[0]]);
                else if(!target[0] && target[1])
                  return validate(editor.grid[target[1]]);
              }
            }
         }         
         for(var i = 0; i < arr.length; i++){            
            return validate(editor.grid[arr[i]]);
         }
      };

      this.createEdgeForLeftNode = function(x,y){         
          var editor = this, 
          ele = editor.jcanvasContainer.find("#new-node-edge.dummy-link");          
          ele.css("left", x + editor.nodeWidth).css("top", y).show();
          ele.find("path").attr("stroke", "grey");
          ele.find(".arrow").css("color", "grey");          
          editor.jcanvasContainer.find("#new-node-down-edge.dummy-link").hide();                  
      };

      this.createEdgeForDownNode = function(current_hovered_node){
          var editor = this,
          ele = editor.jcanvasContainer.find("#new-node-down-edge.dummy-link");
          ele.css("left", current_hovered_node.x).css("top", current_hovered_node.y + editor.nodeHeight);
          editor.jcanvasContainer.find("#new-node-edge.dummy-link").hide();
          ele.show();
          if(current_hovered_node.block_type == "CONDITION" || current_hovered_node.block_type === "ORCHESTRATION")
            ele.find("text").show();            
          else
            ele.find("text").hide();            
      }      

      this.setInitData = function(init_data, workflow_type){
        const editor = this;

        if (init_data.length === 0) {
          editor.nodes = window.NodeUtils.setupWorkflowNodes(workflow_type || 'event');
        } else {
          editor.nodes = init_data.map(item => {
            const xyObj = editor.getXandY(item.c, item.r);
            return Object.assign({}, item, { x: xyObj.x, y: xyObj.y });
          });

          if (workflow_type === 'schedule' && editor.nodes.length === 1 && 
            !_.include(['FOR_LOOP', 'DO_WHILE_LOOP'], editor.nodes[0].block_type)) {
            editor.nodes[0].target = 'C2R1';
            editor.nodes.push(window.NodeUtils.createScheduleConditionNode());
          }
        }

        if (window.isSubflow) {
          window.NodeUtils.updateSubflowNodeType(editor.nodes);
        }

        editor.updateIdsToNodes();
        editor.setMaxRowsAndColumns();
        editor.createAndUpdateGridWithNodePositions();
        editor.createProperEdges();
      };

      this.init = function(options) {
        const { init_data, workflow_status, workflow_type, common_params, subflowsMeta } = options;

        try{
          this.subflowsMeta = subflowsMeta;
          this.common_params = common_params;
          window.gridValidator = new GridValidator(this);
          workflowLogger.invoke({action: workflowLogger.init, initData: init_data});        
          if(workflow_module !== 'alert') {
            this.addExtraNodes(workflow_type);
          }
          else {
            // Restricting adding some extra nodes for alert workflow type for initial phase.
            this.addAlertExtraNodes();
          }

          if(workflow_status == "")
            this.createLHSPallete();
          this.setInitData(init_data, workflow_type);
          this.drawNodesAndEdges();          
          this.attachDragEvents();            
          if(wfStatus == workflowStatusList["draft"] || workflow_status == ""){
            this.attachCloneNodeEvents(this);
          }
          // nodes search - uncomment If the icons grow more
          // if (this.common_params.wf_webreq_feature)  ({
          //   this.attachNodeSearchEvent();
          // }
        }catch(error) {
          workflowLogger.error(error, "Exception in Worflow Editor init()");
        }
      };

      this.showAddLink = function(parent_ele){
        this.jcanvasContainer.find(parent_ele).addClass('hover-link hover-add-link  active-hover');
      };

      this.showRejectLink = function(parent_ele){
        this.jcanvasContainer.find(parent_ele).addClass('hover-link hover-remove-link');
        this.rejectNode = true; 
      };
      
      this.pushNodes = function(target, connected_node_ids, source){ // push into array if not exists
        if(target && jQuery.inArray(target, connected_node_ids) == -1){
          connected_node_ids.push(target);

          var edgeArr = this.edges,
              source_target = (source+'_'+target),
              currentEdge = [], edgeNodes = [];

          for(var i = 0; i < edgeArr.length; i++){ // push nodes between edges
            currentEdge = edgeArr[i];

            if(currentEdge.id == source_target && (currentEdge.lineNodes || currentEdge.stepNodes).length){
              
              edgeNodes = (currentEdge.lineNodes || currentEdge.stepNodes);

              for(var k = 0; k < edgeNodes.length; k++){
                connected_node_ids.push(edgeNodes[k]);
              }
            }

          }
        }
      }

      this.applyAnimation = function(){
        if((typeof(anim_H_arr)!= 'undefined') && (anim_H_arr.length!=0 || anim_V_arr.length!=0)){
          if(anim_H_arr.length != 0)
            var arr = anim_H_arr, slide_type = 'left';
          else
            var arr = anim_V_arr, slide_type = 'top';

          var sw = this.jstage.width(), sh = this.jstage.height(), arr_list = [], jc = this.jcanvasContainer;
          for(var i = 0; i < arr.length; i++){
            jc.find('.link[id^="'+arr[i]+'"], #'+arr[i]).each(function(){
              var cur_elm = this.getBoundingClientRect();
              if((cur_elm.left - 300 < sw) && (cur_elm.top - 300 < sh))
                arr_list.push(this);
            });
            if((i + 1) == arr.length)
              for(var j = 0; j < arr_list.length; j++)
                jQuery(arr_list[j]).addClass('move-node ' + slide_type)
          }
          anim_H_arr = []; anim_V_arr = [];
        }
      }

      this.debugGridView = function(){
        var li = '';
        jQuery.each(this.grid, function(grid_id, obj){
          if(grid_id.length >= 4) // except hidden_events
            li += '<li>'+grid_id+'</li>';
        });
        this.jcanvasContainer.append('<ul class="debug-grid-view">'+li+'</ul>');
        this.jcanvasContainer.find('.debug-grid-view').width(this.maxCols*286);
      };

      this.hasInValidMovingNodes = function(){
        var editor = this,
            hasWrongPosition = false;
        jQuery.each(editor.movingNodes, function(wf_node, obj){
          var source_C = parseInt(obj.c),
              source_R = parseInt(obj.r),
              source_obj = _.find(editor.nodes, function(node){ return node.wf_node === parseInt(wf_node) }),
              targets = source_obj && source_obj.target;

          if(targets && typeof targets != "string"){
            if(targets['0']){ // down connected
              var target_C = editor.getCIndex(targets['0']),
                target_R = editor.getRIndex(targets['0']);

              var isOverlapped = (source_C == target_C && source_R == target_R); // overlapped node
              var sourceAfterTarget = (source_C > target_C); // source is after the target node row
              
              if(isOverlapped || sourceAfterTarget){
                hasWrongPosition = true;
                return false;
              }
            }

            if(targets['1']){ // right connected
              var target_C = editor.getCIndex(targets['1']),
                target_R = editor.getRIndex(targets['1']);

              var isOverlapped = (source_C == target_C && source_R == target_R); // overlapped node
              var sourceBelowTarget = (source_R > target_R); // source is below the target node row              
              
              if(isOverlapped || sourceBelowTarget){
                hasWrongPosition = true;
                return false;
              }
            }
          }
        });
        return hasWrongPosition;
      };

      // this.attachNodeSearchEvent = function() {
      //  jQuery('#search-node')
      //    .change(function() {
      //      var keyword = this.value.toLowerCase();

      //      // show/hide applicable only if keyword >= 3
      //      if(keyword.length > 2) {
      //        jQuery('.drag-source').each(function() {
      //          if (jQuery(this).find('div').text().toLowerCase().search(keyword) > -1) {
      //            jQuery(this).show();
      //          } else {
      //            jQuery(this).hide();
      //          }
      //        });
      //      } else {
      //        jQuery('.drag-source').show();
      //      }
      //      return false;
      //    })
      //    .keyup(function() {
      //      jQuery(this).change();
      //    });
      // }

      this.adjustHeaderTitle = function(){
        if(workflowEditor.workflow_title_elm){
          var headerTitleElm = workflowEditor.workflow_title_elm;
          headerTitleElm.text(workflowEditor.workflow_title_text)
              .removeClass('tooltip')
              .removeAttr('style')
              .width(function(){ return headerTitleElm.width() + 2 });
          
          if(headerTitleElm.height() > 60){
            headerTitleElm.attr('data-original-title', workflowEditor.workflow_title_text)
                .addClass('tooltip')
                .ellipsis({ lines: 2 });
          }
        }
      }
  }

  window.workflowEditor = new WorkflowEditor();

  if (window.subflowEnabled) {
    if (!window.isSubflow) {
      window.workflowEditor.subflowPreview = new WorkflowEditor();
    }
  }
});
