//plugin for static map
var duplicateForwardRelations = [];
var allNodes = [];
var SERVICE_STATUS_NEEDS_ATTENTION = 1;
jQuery.fn.makeStaticDoubleTree = function(json, relationship_array) {


    var allNodesStatic = [];
    var relationArray = [];

    for (i = 0; i < relationship_array.length; i++) {
        relationArray.push(relationship_array[i].relationship_type.backward_relationship.toString());
        relationArray.push(relationship_array[i].relationship_type.forward_relationship.toString());
    }
    json = JSON.parse(json);

    var relationLength = json.forward.length + json.inverse.length;
    //combine forward and backward children
    combineChildren = function(childJson) {
        childJson.inverse.forEach(function(item) {
            item.forward = item.inverse;
        })
        childJson.forward = childJson.forward.concat(childJson.inverse);
        childJson.forward.forEach(function(item) {
            item.children = item.forward;
        })
        childJson.children = childJson.forward;
        return childJson;
    }
    combineChildren(json);

    createUniqueId = function(targetJson) {
        targetJson.uniqueIdentifier = targetJson.type + "_" + targetJson.asset_id;
        targetJson.children.forEach(function(levelTwo) {
            levelTwo.children.forEach(function(targetNode) {
                if (targetNode.type) {
                    targetNode.uniqueIdentifier = targetNode.type + "_" + targetNode.asset_id;
                }
            });
        })
    }
    createUniqueId(json);

    //removing duplicates
    json.children.forEach(function(item) {
            for (i = 0; i < item.children.length; i++) {
                if (jQuery.inArray(item.children[i].uniqueIdentifier, allNodesStatic) != -1) {
                    duplicateForwardRelations.push([item.name, item.children[i].uniqueIdentifier]);
                    item.children.splice(i, 1);
                    i = i - 1;
                } else {
                    allNodesStatic.push(item.children[i].uniqueIdentifier);
                }
            }
        })
        //function to connect the removed duplicates
    connectDuplicate = function() {

        duplicateForwardRelations.forEach(function(item, i) {

            var initalPoints = jQuery(d3.select("[inner-text='" + unEscape(item[0]) + "']")[0]).attr('transform').toString();
            if (initalPoints) {
                initalPoints = initalPoints.substring(10, initalPoints.length - 1);
                initalPointsArray = initalPoints.split(",");
            }

            var finalPoints = jQuery(d3.select("g[unique-identifier='" + unEscape(item[1]) + "']")[0]).attr('transform').toString();
            if (finalPoints) {
                finalPoints = finalPoints.substring(10, finalPoints.length - 1);
                finalPointsArray = finalPoints.split(",");
            }

            d3.select(".svg-container")
                .datum([{
                    "x": parseInt(initalPointsArray[0]),
                    "y": parseInt(initalPointsArray[1])
                }, {
                    "x": parseInt(finalPointsArray[0]),
                    "y": parseInt(finalPointsArray[1])
                }])
                .append("path")
                .attr("id", function() {
                    return "link-" + jQuery(d3.select("[inner-text='" + unEscape(item[0]) + "']")[0]).attr('nodeid') + "-" + jQuery(d3.select("[unique-identifier='" + unEscape(item[1]) + "']")[0]).attr('nodeid');
                })
                .attr("class", "link")
                .attr("d", newDiagonal)
                .attr("stroke", "#444")
                .attr("stroke-width", 2)
                .attr("fill", "none");
        })

    }

    calculateStaticHeight = function(noOfNodes) {
        noOfNodes++;
        if (noOfNodes > 0 && noOfNodes <= 2 && relationLength == 1) {
            jQuery(".overlay-divs-static").css("top", "-215px");
            return "translate(130,-200)"
        } else {
            jQuery(".overlay-divs-static").css("top", "initial");
            return "translate(130,15)"
        }
    }

    //add overlay divs

    window.setTimeout(function() {

        d3.selectAll(".node")[0].forEach(function(path) {
            value = jQuery(path).attr('transform').toString();
            value = value.substring(10, value.length - 1);
            res = value.split(",");
            innerText = jQuery(path).attr('inner-text');
            innerText = innerText.replace("'", "\'");
            impactedServiceStatus = jQuery(path).attr('impacted-service');

            icon = jQuery(path).attr('ci-type');
            url = jQuery(path).attr('ci-link');
            direction = jQuery(path).attr('direction');
            nodeid = jQuery(path).attr('nodeid');
            hasChild = jQuery(path).attr('has-child');

            uniqueIdentifier = jQuery(path).attr("unique-identifier");

            innerLink = "<a href='#' onclick='return false;' ><i class='" + icon + "'></i><span title='" + innerText + "' data-toggle='tooltip'  data-ellipsis='true'>" + innerText + "</span></a>";

            var newdiv = jQuery("<div id=" + nodeid + " unique-identifier=" + uniqueIdentifier + " data-deleted='" + icon + "' class='node-container-div jstree-default'>" + innerLink + " </div>");

            newdiv.css({
                "left": parseInt(res[0]) + 100,
                "top": parseInt(res[1])
            });

            if (uniqueIdentifier == json.uniqueIdentifier && uniqueIdentifier != null) {
                jQuery(newdiv).addClass("root");
                newdiv.css({
                    "left": parseInt(res[0]) + 20,
                    "top": parseInt(res[1])
                });
            }

            if (jQuery.inArray(innerText, relationArray) != -1) {
                jQuery(newdiv).addClass("relation-holder");
                var relationText = "<span title='" + innerText + "' data-toggle='tooltip'  data-ellipsis='true'>" + innerText + "</span>";
                newdiv.css({
                    "left": parseInt(res[0]) + 50,
                    "top": parseInt(res[1]) - 10
                });
                jQuery(newdiv).html(relationText);
            } else if(SERVICE_STATUS_NEEDS_ATTENTION === +impactedServiceStatus){
                newdiv.addClass("health-impacted-node");
                var isChild = uniqueIdentifier !== json.uniqueIdentifier;
                newdiv.toggleClass("child-node", isChild);   
            }

            jQuery(".overlay-divs-static").append(newdiv);
        })
        connectDuplicate();
    }, 1000);


    staticTransform = calculateStaticHeight(allNodesStatic.length);

    var margin = {
            top: 20,
            right: 120,
            bottom: 20,
            left: 120
        },
        width = 550 - margin.right - margin.left,
        height = 800 - margin.top - margin.bottom;

    var i = 0,
        duration = 750,
        root;

    var tree = d3.layout.tree()
        .size([height, width]);

    var diagonal = d3.svg.diagonal()
        .projection(function(d) {
            return [d.y, d.x];
        });
    var svg = d3.select(".static-doubletree-container").append("svg")
        .attr("width", width + margin.right + margin.left)
        .attr("height", height + margin.top + margin.bottom)
        .append("g")
        .attr("class", "svg-container")
        .attr("transform", staticTransform);

    root = json;
    root.x0 = height / 2;
    root.y0 = 0;

    //update the tree structure

    update = function(source) {

        var nodes = tree.nodes(root).reverse(),
            links = tree.links(nodes);

        nodes.forEach(function(d) {
            d.y = d.depth * 160;
        });

        var node = svg.selectAll("g.node")
            .data(nodes, function(d) {
                return d.id || (d.id = ++i);
            });

        var nodeEnter = node.enter().append("g")
            .attr("class", "node")
            .attr("transform", function(d) {
                return "translate(" + source.y0 + "," + source.x0 + ")";
            })
            .attr("inner-text", function(d) {
                return d.name;
            })
            .attr("nodeid", function(d) {
                return d.id;
            })
            .attr("ci-type", function(d) {
                return d.ciTypeCls;
            })
            .attr("impacted-service", function(d) {
                return d.health;
            })
            .attr("parent-id", function(d) {
                if (d.parent) {
                    return d.parent.id;
                }
            })
            .attr("child-id", function(d) {
                var childId = "";
                if (d.children) {
                    d.children.forEach(function(child) {
                        if (d.depth == child.depth - 1) {
                            childId = childId + "-" + child.id;
                        }
                    });
                    return childId;
                } else {
                    return "none";
                }

            })
            .attr("ci-link", function(d) {
                return d.link;

            })
            .attr("unique-identifier", function(d) {
                return d.uniqueIdentifier;
            })
            .attr("has-child", function(d) {
                if (d.children) {
                    return "true";
                } else {
                    return "false"
                }
            });

        nodeEnter.append("circle")
            .attr("r", "4.5");

        var nodeUpdate = node.transition()
            .duration(duration)
            .attr("transform", function(d) {
                return "translate(" + d.y + "," + d.x + ")";
            });

        nodeUpdate.select("circle")
            .attr("r", "4.5");

        nodeUpdate.select("text")
            .style("fill-opacity", 1);

        var nodeExit = node.exit().transition()
            .duration(duration)
            .attr("transform", function(d) {
                return "translate(" + source.y + "," + source.x + ")";
            })
            .remove();

        nodeExit.select("circle")
            .attr("r", "4.5");

        nodeExit.select("text")
            .style("fill-opacity", 1e-6);

        var link = svg.selectAll("path.link")
            .data(links, function(d) {
                return d.target.id;
            });

        link.enter().insert("path", "g")
            .attr("class", "link")
            .attr("d", function(d) {
                var o = {
                    x: source.x0,
                    y: source.y0
                };
                return diagonal({
                    source: o,
                    target: o
                });
            });


        link.transition()
            .duration(duration)
            .attr("d", diagonal);


        link.exit().transition()
            .duration(duration)
            .attr("d", function(d) {
                var o = {
                    x: source.x,
                    y: source.y
                };
                return diagonal({
                    source: o,
                    target: o
                });
            })
            .remove();


        nodes.forEach(function(d) {
            d.x0 = d.x;
            d.y0 = d.y;
        });
    }

    update(root);


};


/* interactive map plugin */

/* certain values have been hard coded for proper plotting of objects in the map - setting proper height,width and other similar attributes */


var duplicateChildRelations = [];
var duplicateChildRelationsArray = {};
var forwardRelations = [];
var inverseRelations = [];
var CInodesWithChildren = [];
var AgentsWithChildren = [];
var departmentWithChildren = [];
var requesterWithChildren = [];
var plottedPointsList = {};
var global_targetNode;
var dimensionArray;
var isAdminFlag;
var global_clickedNode;
var global_CiType;
var haveChildrenData = {};
var latestChildren;
var addDialogFlag = false;
var validationFlagQuickAdd = false;

jQuery.fn.interactiveAssetMap = function(options) {
    var itemArray = [];
    var departmentArray = [];
    var agentsArray = [];
    var requesterArray = [];

    var defaultConfig = {
        json: null,
        relationship_array: null,
        flag: null,
        duplicateRelations: null,
        callDepth: null,
        baseAssetId: null,
        isAdmin: true,
        maxDepth: 100,
        global_heightValue: 900,
        global_transformValue: "translate(200,700)"
    };

    var settings = jQuery.extend(defaultConfig, options);

    combineChildren = function(childJson) {
        childJson.inverse.forEach(function(item) {
            item.forward = item.inverse;
        })
        childJson.forward = childJson.forward.concat(childJson.inverse);
        childJson.forward.forEach(function(item) {
            item.children = item.forward;
        })
        childJson.children = childJson.forward;
        return childJson;
    }

    createUniqueId = function(targetJson) {
        targetJson.uniqueIdentifier = targetJson.type + "_" + targetJson.asset_id;
        targetJson.children.forEach(function(levelTwo) {
            levelTwo.children.forEach(function(targetNode) {
                if (targetNode.type) {
                    targetNode.uniqueIdentifier = targetNode.type + "_" + targetNode.asset_id;
                }
            });
        })
        return targetJson;
    }


    isAdminFlag = settings.isAdmin;
    var ciClassification;
    settings.global_transformValue = "translate(200,700)";
    allNodes.push(settings.json.uniqueIdentifier);

    for (i = 0; i < relationship_array.length; i++) {
        inverseRelations.push(
            doEscape(settings.relationship_array[i].relationship_type.backward_relationship.toString())
        );
        forwardRelations.push(
            doEscape(settings.relationship_array[i].relationship_type.forward_relationship.toString())
        );
    }

    var relationArray = [];
    for (i = 0; i < relationship_array.length; i++) {
        relationArray.push(settings.relationship_array[i].relationship_type.backward_relationship.toString());
        relationArray.push(settings.relationship_array[i].relationship_type.forward_relationship.toString());
    }

    if (!settings.flag) {
        combineChildren(settings.json);
        createUniqueId(settings.json);
        var thisParent = settings.json.uniqueIdentifier;
        var parentArray = [];
        parentArray.push(thisParent);
        settings.json.children.forEach(function(item) {
            for (i = 0; i < item.children.length; i++) {
                plottedPointsList[item.children[i].uniqueIdentifier] = parentArray;
            }
        })
        settings.json.children.forEach(function(item) {
            if (item.children) {
                for (i = 0; i < item.children.length; i++) {
                    if (jQuery.inArray(item.children[i].uniqueIdentifier, allNodes) != -1) {
                        duplicateForwardRelations.push([item.name, item.children[i].uniqueIdentifier]);
                        item.children.splice(i, 1);
                        i = i - 1;
                    } else {
                        allNodes.push(item.children[i].uniqueIdentifier);
                    }
                }
            }
        })
    }

    //remove already plotted relations inverse/forward and plot only one
    preProcessChild = function(childJson) {
        parentArray = [];
        var thisParent = childJson.uniqueIdentifier;

        parentArray.push(thisParent);
        childJson.children.forEach(function(item) {
            for (i = 0; i < item.children.length; i++) {
                if (plottedPointsList[item.children[i].uniqueIdentifier]) {
                    if (jQuery.inArray(thisParent, plottedPointsList[item.children[i].uniqueIdentifier]) == -1) {
                        plottedPointsList[item.children[i].uniqueIdentifier].push(thisParent);
                    }
                } else {
                    plottedPointsList[item.children[i].uniqueIdentifier] = parentArray;
                }
            }
        })

        var index = 0;
        var spliceFlag = false;
        for (var parentIterator = 0; parentIterator < childJson.children.length; parentIterator++) {
            item = childJson.children[parentIterator];
            for (var iterator = 0; iterator < item.children.length; iterator++) {

                if (jQuery.inArray(item.children[iterator].uniqueIdentifier, plottedPointsList[thisParent]) != -1) {
                    if (item.children.length == 1) {
                        childJson.children.splice(index, 1);
                        spliceFlag = true;
                    } else {

                        for (removeIndex = item.children.length - 1; removeIndex >= 0; removeIndex--) {
                            if (jQuery.inArray(item.children[removeIndex].uniqueIdentifier, plottedPointsList[thisParent]) != -1) {
                                item.children.splice(removeIndex, 1);
                            }
                        }

                        if (item.children.length == 0) {
                            childJson.children.splice(index, 1);
                        }
                    }
                }
            }
            if (!spliceFlag) {
                index = index + 1;
            } else {
                spliceFlag = false;
                parentIterator--;
            }
        }
        return childJson;
    }

    //remove duplicates among levels
    processNextLevel = function(newjson, targetNode, depth) {
        duplicateChildRelations = [];
        newjson.forEach(function(item) {
            if (item.children) {

                for (i = 0; i < item.children.length; i++) {

                    if (jQuery.inArray(item.children[i].uniqueIdentifier, allNodes) != -1) {

                        duplicateChildRelations.push([item.name, item.children[i].uniqueIdentifier, item]);
                        item.children.splice(i, 1);
                        i = i - 1;
                    } else {
                        allNodes.push(item.children[i].uniqueIdentifier);
                    }
                }
            }
        })

        if (duplicateChildRelationsArray[depth]) {
            duplicateChildRelationsArray[depth] = duplicateChildRelationsArray[depth].concat(duplicateChildRelations);
        } else {
            duplicateChildRelationsArray[depth] = duplicateChildRelations;
        }
        return newjson;
    }

    //recursively iterate over the json file to find the location of new children

    iterateJson = function(json, targetNode, newjson, targetUniqueIdentifier) {

        var unEscapedUniqueId = unEscape(targetUniqueIdentifier);
        if (json.uniqueIdentifier == unEscapedUniqueId) {
            json.children = newjson;
            return;
        }

        if (json.children) {
            json.children.forEach(function(item) {
                if (item.children) {
                    item.children.forEach(function(x) {
                        if (x.uniqueIdentifier == unEscapedUniqueId) {
                            latestChildren = newjson;
                            x.children = newjson;
                            return;
                        }
                    })
                }
                if (typeof item == "object") {
                    if (item.children) {
                        item.children.forEach(function(x) {
                            iterateJson(x, targetNode, newjson, targetUniqueIdentifier);
                        })
                    }
                }
            })
        }
    }

    attachNewChild = function(childJson, hasChild, targetNodeName, depth, baseAssetId, targetNode) {

        childJson = combineChildren(childJson);
        childJson = createUniqueId(childJson);
        childJson = preProcessChild(childJson);
        var newjson = childJson.children;
        if (newjson.length <= 0) {
            targetNode.removeClass("loading-box");
            targetNode.find("i").css("visibility", "visible");
            targetNode.find(".caret-symbol").addClass("expanded");
            //remove caret symbol for nodes whose all children are already expanded
            var ciClass = targetNode.attr("ci-class");
            var targetId = targetNode.attr("asset-id");
            if (ciClass == "item") {
                CInodesWithChildren = removeItemFromArray(CInodesWithChildren, targetId);
            } else if (ciClass == "requester") {
                requesterWithChildren = removeItemFromArray(requesterWithChildren, targetId);
            } else if (ciClass == "agent") {
                AgentsWithChildren = removeItemFromArray(AgentsWithChildren, targetId);
            } else if (ciClass == "department") {
                departmentWithChildren = removeItemFromArray(departmentWithChildren, targetId);
            }
            return false;
        }

        var targetUniqueId = jQuery(targetNode).attr("unique-identifier");


        if (!hasChild) {
            newjson = processNextLevel(newjson, targetNodeName, depth);
        }

        iterateJson(json, targetNodeName, newjson, targetUniqueId);

        options = {
            json: json,
            relationship_array: relationship_array,
            flag: true,
            duplicateRelations: duplicateChildRelations,
            callDepth: parseInt(depth) + 1,
            baseAssetId: baseAssetId,
            isAdmin: isAdmin

        }
        redrawTree(options);
    }


    processCaret = function(caretArray, ci_type) {
        caretArray = jQuery.unique(caretArray);
        caretArray.forEach(function(id) {
            var targetNode = jQuery(".node-container-div[pk-id='" + id + "'][ci-class='" + ci_type + "']");
            targetNode.find('.caret-symbol').show();
            targetNode.attr("data-caret", "true");
            if (targetNode.attr("has-child") == "true") {
                targetNode.find(".caret-symbol").addClass("expanded");
            }

        })

    }

    highlightLinks = function(linkSelector) {
        linkSelector = linkSelector.replace('#', '');
        var sel = linkSelector.replace(/(['])/g, '\\$1');
        d3.selectAll('[id=' + sel + ']').style("stroke", "#fda93f");
        d3.selectAll('[id=' + sel + ']').attr("marker-end", "url(#arrow-yellow)");
    }


    addCaretSymbol = function(data) {
        CInodesWithChildren = CInodesWithChildren.concat(data["Cmdb::ConfigItem"]);
        processCaret(CInodesWithChildren, "item");
        AgentsWithChildren = AgentsWithChildren.concat(data["Agent"]);
        processCaret(AgentsWithChildren, "agent");
        departmentWithChildren = departmentWithChildren.concat(data["Itil::Department"]);
        processCaret(departmentWithChildren, "department");
        requesterWithChildren = requesterWithChildren.concat(data["User"]);
        processCaret(requesterWithChildren, "requester");
    }

    connectDuplicate = function(duplicateRelations, depth) {

        if (duplicateRelations) {
            duplicateRelations.forEach(function(item, i) {

                var thisParent;
                if (item[2]) {
                    thisParent = item[2].parent.uniqueIdentifier;
                }
                var parentNodeName;
                var nextDepth = parseInt(depth) + 1;
                depth = depth.toString();
                var finalPoints, finalPointsArray = [];
                var initalPoints, initalPointsArray = [];
                var initalPoints1, initalPointsArray1 = [];
                var points, point1, point2, transform1, transform2, singlePoint;

                for (i = settings.maxDepth; i >= 0; i = i - 2) {
                    if (jQuery(d3.select("g[unique-identifier='" + unEscape(item[1]) + "'][depth='" + i + "']")[0])[0]) {
                        finalPoints = jQuery(d3.select("g[unique-identifier='" + unEscape(item[1]) + "'][depth='" + i + "']")[0]).attr('transform').toString();
                    }
                }

                if (finalPoints) {
                    finalPoints = finalPoints.substring(10, finalPoints.length - 1);
                    finalPointsArray = finalPoints.split(",");
                }

                var assetid = jQuery(d3.select("[unique-identifier='" + unEscape(item[1]) + "']")[0]).attr('asset-id');

                var id = "link-" + assetid + "-" + item[0].replace(/\s/g, '') + "-" + depth;

                if (d3.select("[inner-text='" + unEscape(item[0]) + "'][depth='" + depth + "']")[0][0]) {
                    points = d3.selectAll("[inner-text='" + unEscape(item[0]) + "'][depth='" + depth + "']");
                    for (i = 0; i < points[0].length; i++) {
                        singlePoint = jQuery(points[0][i]);
                        transform1 = singlePoint.attr('transform');
                        parentNodeName = singlePoint.attr('parent-list');
                        if (transform1 && (thisParent == parentNodeName)) {
                            initalPoints = transform1.substring(10, transform1.length - 1);
                            initalPointsArray = initalPoints.split(",");

                            if (jQuery.browser.msie) {
                                var initialValue1 = initalPointsArray[0].substring("0", initalPointsArray[0].indexOf(" "));
                                var initialValue2 = initalPointsArray[0].substring(initalPointsArray[0].indexOf(" ") + 1, initalPointsArray[0].length);
                                var finalValue1 = finalPointsArray[0].substring("0", finalPointsArray[0].indexOf(" "));
                                var finalValue2 = finalPointsArray[0].substring(finalPointsArray[0].indexOf(" ") + 1, finalPointsArray[0].length);
                                d3.select(".svg-container")
                                    .datum([{
                                        "x": parseInt(initialValue1),
                                        "y": parseInt(initialValue2)
                                    }, {
                                        "x": parseInt(finalValue1),
                                        "y": parseInt(finalValue2)
                                    }])
                                    .append("path")
                                    .attr("id", function() {
                                        return id;
                                    })
                                    .attr("class", "link")
                                    .attr("d", newDiagonal)
                                    .attr("stroke", "#444")
                                    .attr("stroke-width", 2)
                                    .attr("fill", "none");
                            } else {

                                d3.select(".svg-container")
                                    .datum([{
                                        "x": parseInt(initalPointsArray[0]),
                                        "y": parseInt(initalPointsArray[1])
                                    }, {
                                        "x": parseInt(finalPointsArray[0]),
                                        "y": parseInt(finalPointsArray[1])
                                    }])
                                    .append("path")
                                    .attr("id", function() {
                                        return id;
                                    })
                                    .attr("class", "link")
                                    .attr("d", newDiagonal)
                                    .attr("stroke", "#444")
                                    .attr("stroke-width", 2)
                                    .attr("fill", "none");
                            }
                        }
                    }
                }
            })
        }
    }

    calculateLayoutSize = function(noOfNodes) {

            dimensionArray = { 100: 300, 300: 400, 500: 500, 700: 600, 900: 700, 1100: 800, 1300: 900, 1500: 1000, 1700: 1100, 1900: 1200, 2100: 1300 };

            if (noOfNodes > 0 && noOfNodes <= 2) {
                settings.global_heightValue = 100;
                settings.global_transformValue = "translate(200," + dimensionArray[100] + ")";
            } else if (noOfNodes > 2 && noOfNodes <= 3) {
                settings.global_heightValue = 300;
                settings.global_transformValue = "translate(200," + dimensionArray[300] + ")";
            } else if (noOfNodes > 3 && noOfNodes <= 5) {
                settings.global_heightValue = 500;
                settings.global_transformValue = "translate(200," + dimensionArray[500] + ")";
            } else if (noOfNodes > 5 && noOfNodes <= 10) {
                settings.global_heightValue = 700;
                settings.global_transformValue = "translate(200," + dimensionArray[700] + ")";
            } else if (noOfNodes > 10 && noOfNodes <= 20) {
                settings.global_heightValue = 900;
                settings.global_transformValue = "translate(200," + dimensionArray[900] + ")";
            } else if (noOfNodes > 20 && noOfNodes <= 30) {
                settings.global_heightValue = 1100;
                settings.global_transformValue = "translate(200," + dimensionArray[1100] + ")";
            } else if (noOfNodes > 30 && noOfNodes <= 40) {
                settings.global_heightValue = 1300;
                settings.global_transformValue = "translate(200," + dimensionArray[1300] + ")";
            } else if (noOfNodes > 40 && noOfNodes <= 50) {
                settings.global_heightValue = 1500;
                settings.global_transformValue = "translate(200," + dimensionArray[1500] + ")";
            } else if (noOfNodes > 50 && noOfNodes <= 60) {
                settings.global_heightValue = 1700;
                settings.global_transformValue = "translate(200," + dimensionArray[1700] + ")";
            } else if (noOfNodes > 60 && noOfNodes <= 70) {
                settings.global_heightValue = 1900;
                settings.global_transformValue = "translate(200," + dimensionArray[1900] + ")";
            } else if (noOfNodes > 70) {
                settings.global_heightValue = 2100;
                settings.global_transformValue = "translate(200," + dimensionArray[2100] + ")";
            }
        } //end of calculate

    //update tree structure
    update = function(source) {
            var nodes = tree.nodes(root).reverse(),
                links = tree.links(nodes);
            nodes.forEach(function(d) {
                d.y = d.depth * 180; //180 is hardcoded to decide the length of each tree branch
            });

            var node = svg.selectAll("g.node")
                .data(nodes, function(d) {
                    return d.id || (d.id = ++i);
                });

            var nodeEnter = node.enter().append("g")
                .attr("class", "node")
                .attr("transform", function(d) {
                    return "translate(" + source.y0 + "," + source.x0 + ")";
                })
                .attr("inner-text", function(d) {
                    return d.name;
                })
                .attr("nodeid", function(d) {
                    return d.id + "-" + d.depth;
                })
                .attr("ci-type", function(d) {
                    return d.ciTypeCls;
                })
                .attr("parent-list", function(d) {

                    var list;
                    if (!d.ciTypeCls && d.parent) {
                        list = d.parent.type + "_" + d.parent.asset_id;
                        return list;
                    } else if (d.parent && d.parent.parent) {
                        list = d.parent.name + "-" + d.parent.parent.type + "_" + d.parent.parent.asset_id;
                        return list;
                    }
                })
                .attr("child-list", function(d) {
                    var list = "";

                    if (d.children && d.children.length > 0) {
                        if (d.type) {
                            for (var i = 0; i < d.children.length; i++) {
                                list = d.children[i].name + "-" + list;
                            }
                        } else {
                            for (var i = 0; i < d.children.length; i++) {
                                uniqueIdentifier = d.children[i].type + "_" + d.children[i].asset_id;
                                list = uniqueIdentifier + "-" + list;
                            }
                        }
                    }

                    return list;
                })
                .attr("parent-id", function(d) {
                    if (d.parent) {
                        return d.parent.id + "-" + d.parent.depth;
                    }

                }).attr("asset-id", function(d) {
                    if (d.asset_id) {
                        return d.asset_id;
                    }
                })
                .attr("child-id", function(d) {
                    var childId = "";
                    if (d.children) {
                        d.children.forEach(function(child) {
                            if (d.depth == child.depth - 1) {
                                childId = childId + "-" + child.id;
                            }
                        });
                        return childId;
                    } else {
                        return "none";
                    }
                })
                .attr("ci-link", function(d) {
                    return d.link;

                })
                .attr("has-child", function(d) {
                    if (d.children) {
                        return "true";
                    } else {
                        return "false"
                    }
                })
                .attr("depth", function(d) {
                    return d.depth;
                })
                .attr("pk-id", function(d) {
                    return d.pk_id;
                })
                .attr("unique-identifier", function(d) {
                    if (d.type) {
                        return d.type + "_" + d.asset_id;
                    } else {
                        return "relation-holder";
                    }

                })
                .attr("agent-permission", function(d) {
                    return d.agent_permission;
                });

            nodeEnter.append("circle")
                .attr("r", "4.5");

            var nodeUpdate = node.transition()
                .duration(duration)
                .attr("transform", function(d) {
                    return "translate(" + d.y + "," + d.x + ")";
                });

            nodeUpdate.select("circle")
                .attr("r", "4.5");

            nodeUpdate.select("text")
                .style("fill-opacity", 1);

            var nodeExit = node.exit().transition()
                .duration(duration)
                .attr("transform", function(d) {
                    return "translate(" + source.y + "," + source.x + ")";
                })
                .remove();

            nodeExit.select("circle")
                .attr("r", "4.5");

            nodeExit.select("text")
                .style("fill-opacity", 1e-6);

            var link = svg.selectAll("path.link")
                .data(links, function(d) {
                    return d.target.id;
                });

            link.enter().insert("path", "g")
                .attr("class", "link")
                .attr("d", function(d) {
                    var o = {
                        x: source.x0,
                        y: source.y0
                    };
                    return diagonal({
                        source: o,
                        target: o
                    });
                })
                .attr("id", function(d) {
                    if (d.source.ciTypeCls) {
                        var assetid = d.source.asset_id;
                        var id = "link-" + assetid + "-" + doEscape(d.target.name.replace(/\s/g, '')) + "-" + d.target.depth;
                    } else if (d.target.ciTypeCls) {
                        var assetid = d.target.asset_id;
                        var id = "link-" + assetid + "-" + doEscape(d.source.name.replace(/\s/g, '')) + "-" + d.source.depth;
                    } else {
                        var assetid = d.source.asset_id;
                        var id = "link-" + assetid + "-" + doEscape(d.target.name.replace(/\s/g, '')) + "-" + d.target.depth;
                    }
                    return id;
                })
                .attr("marker-end", "url(#arrow)");

            link.transition()
                .duration(duration)
                .attr("d", diagonal);

            link.exit().transition()
                .duration(duration)
                .attr("d", function(d) {
                    var o = {
                        x: source.x,
                        y: source.y
                    };
                    return diagonal({
                        source: o,
                        target: o
                    });
                })
                .remove();

            nodes.forEach(function(d) {
                d.x0 = d.x;
                d.y0 = d.y;
            });
        } //update end

    //adding overlay divs
    window.setTimeout(function() {

        d3.selectAll(".node")[0].forEach(function(path) {

            var value = jQuery(path).attr('transform').toString();
            value = value.substring(10, value.length - 1);
            var res = value.split(",");
            var innerText = jQuery(path).attr('inner-text');
            var icon = jQuery(path).attr('ci-type');
            var url = jQuery(path).attr('ci-link');
            var nodeid = jQuery(path).attr('nodeid');
            var hasChild = jQuery(path).attr('has-child');
            var pkId = jQuery(path).attr("pk-id");
            var assetid = jQuery(path).attr('asset-id');
            var depth = jQuery(path).attr('depth');
            var childId = jQuery(path).attr('child-id');
            var parentList = jQuery(path).attr('parent-list');
            var childList = jQuery(path).attr('child-list');
            var childList = jQuery(path).attr('child-list');
            var deletedFlag = false;
            var uniqueIdentifier = jQuery(path).attr('unique-identifier');
            var agentPremission = jQuery(path).attr('agent-permission');
            agentPremission = agentPremission == 'true' ? true : false
            
            if (icon) {
                if (icon.indexOf("deleted") >= 0) {
                    deletedFlag = true;
                }
            }

            innerLink = "<a href='#'  onclick='return false;'><i class='" + icon + "'></i><span class='name-container' data-toggle='tooltip' title='" + innerText + "' data-ellipsis='true' >" + innerText + "</span></a>";
            ciClassification = findCIType(icon);

            if (settings.callDepth == 1 && depth == 2) {
                if (ciClassification == "item") {
                    itemArray.push(pkId);
                } else if (ciClassification == "requester") {
                    requesterArray.push(pkId)
                } else if (ciClassification == "agent") {
                    agentsArray.push(pkId);
                } else if (ciClassification == "department") {
                    departmentArray.push(pkId);
                }
            }


            var newdiv = jQuery("<div id=" + nodeid + " unique-identifier='" + uniqueIdentifier + "' pk-id='" + pkId + "' class='node-container-div jstree-default' node-name='" + innerText + "' deleted='" + deletedFlag + "' ci-class='" + ciClassification + "'   ci-type='" + icon + "' child-list='" + childList + "' parent-list='" + parentList + "' child-id=" + childId + " has-child=" + hasChild + " depth=" + depth + " asset-id=" + assetid + ">" + innerLink + "<a href='#' class='caret-symbol' ><span class='ficon-arrow'></span></a> </div>");

            newdiv.css({
                "left": parseInt(res[0]) - 76,
                "top": parseInt(res[1]) - 15
            });

            if (jQuery.browser.msie) {
                var leftValue = res[0].substring("0", res[0].indexOf(" "));
                var topValue = res[0].substring(res[0].indexOf(" ") + 1, res[0].length);
                newdiv.css({
                    "left": parseInt(res[0]) - 76,
                    "top": topValue - 15
                });
            }

            if (uniqueIdentifier == settings.json.uniqueIdentifier && uniqueIdentifier != null) {
                jQuery("#main-asset-name").html(settings.json.name);
                jQuery("#main-asset-icon").attr("data-name", icon);
                jQuery("#main-asset-icon").attr("class", icon);
                jQuery(newdiv).addClass("root");
                newdiv.css({
                    "left": parseInt(res[0]) - 170,
                    "top": parseInt(res[1]) - 20
                });
            }

            if (jQuery.inArray(innerText, relationArray) != -1) {
                jQuery(newdiv).addClass("relation-holder");
                var relationInnerText = "<span data-toggle='tooltip' data-ellipsis='true' data-placement='bottom' title='" + innerText + "'>" + innerText + "</span>"
                jQuery(newdiv).html(relationInnerText);
                newdiv.css({
                    "left": parseInt(res[0]) - 75,
                    "top": parseInt(res[1]) - 30
                });

                if (jQuery.browser.msie) {
                    var leftValue = res[0].substring("0", res[0].indexOf(" "));
                    var topValue = res[0].substring(res[0].indexOf(" ") + 1, res[0].length);
                    newdiv.css({
                        "left": leftValue - 75,
                        "top": topValue - 30
                    });
                }
            }
            var addNewChild;
            var hoverButtons = jQuery("<div class='hover-button-container'></div>");
            if (isAdmin && !deletedFlag && agentPremission) {
                addNewChild = jQuery("<div class='add-new-child hover-buttons' ><span data-toggle='tooltip' title='"+ I18n.t('js_translations.cmdb.add_relationship') +"' class='ficon-add-white'></span></div>");
                hoverButtons.append(addNewChild)
            }

            var viewAssetDetails = jQuery("<div class='view-asset-details hover-buttons'><span data-toggle='tooltip' title='"+ I18n.t('js_translations.cmdb.view_asset_details') +"' class='ficon-view-asset-details'></span></div>");
            var hoverButtons = hoverButtons.append(viewAssetDetails);

            if (newdiv.hasClass("root") && isAdmin) {
                var addRightChild = jQuery("<div class='add-new-child right-child'><span class='ficon-add-white'></span></div>");
                newdiv.append(addRightChild);
                addRightChild.hide();
            } else if (!newdiv.hasClass("relation-holder")) {
                newdiv.append(hoverButtons);
                viewAssetDetails.css({
                    "right": 25
                });
                if (isAdmin && !deletedFlag && agentPremission) {
                    addNewChild.css({
                        "right": 25
                    });
                    viewAssetDetails.css({
                        "right": 3
                    });
                }

            }
            newdiv.hide();
            jQuery(".overlay-divs").append(newdiv);
            jQuery(".add-new-child span").tooltip({
                container: 'body',
                placement: 'bottom'
            });
            jQuery(".view-asset-details span").tooltip({
                container: 'body',
                placement: 'bottom'
            });

            newdiv.show('fast');
        })

        if (typeof latestChildren != 'undefined') {
            latestChildren.forEach(function(childItem) {
                childItem.children.forEach(function(t) {

                    var t_ciType = findCIType(t.ciTypeCls);
                    if (t_ciType == "item") {
                        itemArray.push(t.pk_id);
                    } else if (t_ciType == "requester") {
                        requesterArray.push(t.pk_id)
                    } else if (t_ciType == "agent") {
                        agentsArray.push(t.pk_id);
                    } else if (t_ciType == "department") {
                        departmentArray.push(t.pk_id);
                    }
                })
            })
        }

        haveChildrenData["Cmdb::ConfigItem"] = itemArray;
        haveChildrenData["Itil::Department"] = departmentArray;
        haveChildrenData["Agent"] = agentsArray;
        haveChildrenData["User"] = requesterArray;

        baseAssetId = parseInt(settings.baseAssetId);
        var targetAssetType;

        if (typeof global_targetNode == 'undefined') {
            targetAssetType = "item";
        } else {
            targetAssetType = global_targetNode.attr("ci-class");
        }

        var sendData = {
            "plotted_items": haveChildrenData,
            "obj_id": baseAssetId,
            "obj_type": targetAssetType
        }
        jQuery.ajax({
            url: "/cmdb/items/have_children",
            type: "post",
            data: sendData,
            success: function(data) {
                addCaretSymbol(data);
            },
            error: function(XMLHttpRequest, textStatus, errorThrown) {
                console.log("Status: " + textStatus);
                console.log("Error: " + errorThrown);
            }
        });

        //tooltip initialisations

        jQuery("[data-ellipsis=true]").each(function() {
            if (jQuery(this).is(':visible')) {
                var ele = jQuery(this)[0];
                var title = jQuery(ele).text();
                if (!jQuery(ele).attr("title"))
                    jQuery(ele).attr("title", title);
                if (!isEllipsisActive(ele)) {
                    jQuery(ele).removeAttr('title');
                    if (ele._tippy) ele._tippy.destroy();
                } else {
                    if (!ele._tippy) {
                        tippy(ele, { content: title });
                    } else {
                        ele._tippy.setContent(title);
                    }
                }
            }
        });

        var keyDepth = parseInt(settings.callDepth) - 1;
        connectDuplicate(duplicateForwardRelations, 1);

        if (settings.flag) {
            for (i = 3; i <= settings.maxDepth; i = i + 2) {
                var keyDepth = parseInt(i) - 1;
                connectDuplicate(duplicateChildRelationsArray[keyDepth], i);

            }
        }
    }, 1000);

    calculateLayoutSize(allNodes.length);
    var margin = {
            top: 20,
            right: 120,
            bottom: 20,
            left: 120
        },
        width = 5060 - margin.right - margin.left,
        height = settings.global_heightValue - margin.top - margin.bottom;

    var i = 0,
        duration = 0,
        root;

    var tree = d3.layout.tree()
        .size([height, width]);

    var diagonal = d3.svg.diagonal()
        .projection(function(d) {
            return [d.y, d.x];
        });


    var svg = d3.select(".dynamic-doubletree-container").append("svg")
        .attr("width", width + margin.right + margin.left)
        .attr("height", height + margin.top + margin.bottom + 1000)
        .append("g")
        .attr("class", "svg-container")
        .attr("transform", settings.global_transformValue);

    defs = svg.append("defs")

    defs.append("marker")
        .attr({
            "id": "arrow",
            "viewBox": "2 -5 10 10",
            "refX": 14,
            "refY": 0,
            "markerWidth": 6,
            "markerHeight": 6,
            "orient": "auto"
        })
        .append("path")
        .attr("d", "M0,-5L10,0L0,5")
        .attr("class", "arrowHead");

    defs.append("marker")
        .attr({
            "id": "arrow-yellow",
            "viewBox": "2 -5 10 10",
            "refX": 10,
            "refY": 0,
            "markerWidth": 6,
            "markerHeight": 6,
            "orient": "auto"
        })
        .append("path")
        .attr("d", "M0,-5L10,0L0,5")
        .attr("class", "arrowHead");

    root = settings.json;
    root.x0 = height / 2;
    root.y0 = 0;

    update(root);

    highlightPath = function(node) {

            //backward relation highlight
            var hoveredNode = jQuery(node).attr("unique-identifier");
            var hoverNodeId = jQuery(node).attr("asset-id");
            var hoverNodeDepth = jQuery(node).attr("depth");
            var hoverNodeType = jQuery(node).attr("ci-type");

            if (jQuery(node).hasClass("relation-holder")) {
                return false;
            }

            var uniqueId = jQuery(node).attr("asset-id");
            var parentList = jQuery(node).attr("parent-list");
            var depth = jQuery(node).attr("depth");
            depth = parseInt(depth) - 1;
            var rel = parentList.substring(0, parentList.indexOf("-")).replace(/\s/g, '');
            var assetName = parentList.substring(parentList.indexOf("-") + 1, parentList.length);

            var assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(assetName) + "']")[0]).attr('asset-id');

            var nodeParentForHighlight = jQuery("[asset-id='" + assetNameUniqueId + "']").attr("unique-identifier");

            var linkSelector1 = "#link-" + uniqueId + "-" + rel + "-" + depth;
            var linkSelector2 = "#link-" + assetNameUniqueId + "-" + rel + "-" + depth;
            var nodeParentForHighlight = jQuery("[asset-id='" + assetNameUniqueId + "']").attr("unique-identifier");
            highlightLinks(linkSelector1);
            highlightLinks(linkSelector2);

            jQuery(d3.selectAll("[inner-text='" + unEscape(parentList.substring(0, parentList.indexOf("-"))) + "'][depth='" + depth + "'][parent-list='" + unEscape(nodeParentForHighlight) + "']")[0][0]).children().css({
                "fill": "#fda93f",
                "stroke": "#fda93f"
            });

            for (i = 0; i < duplicateForwardRelations.length; i++) {

                if (duplicateForwardRelations[i][1] == hoveredNode) {

                    uniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(duplicateForwardRelations[i][1]) + "']")[0]).attr('asset-id');
                    rel = duplicateForwardRelations[i][0].replace(/\s/g, '');
                    linkSelector1 = "#link-" + uniqueId + "-" + rel + "-" + depth;
                    assetName = jQuery(d3.select("[inner-text='" + unEscape(duplicateForwardRelations[i][0]) + "'][depth='" + depth + "']")[0]).attr('parent-list');
                    assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(assetName) + "']")[0]).attr('asset-id');
                    linkSelector2 = "#link-" + assetNameUniqueId + "-" + rel + "-" + depth;

                    highlightLinks(linkSelector1);
                    highlightLinks(linkSelector2);

                    jQuery(d3.selectAll("[inner-text='" + unEscape(duplicateForwardRelations[i][0]) + "'][depth='" + depth + "']")[0][0]).children().css({
                        "fill": "#fda93f",
                        "stroke": "#fda93f"
                    });

                }

            }

            //to highlight connections to nth level on hover

            for (var key in duplicateChildRelationsArray) {

                var depth = parseInt(key) + 1;
                duplicateChildRelations = duplicateChildRelationsArray[key];
                for (i = 0; i < duplicateChildRelations.length; i++) {

                    if (duplicateChildRelations[i][1] == hoveredNode) {
                        uniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(duplicateChildRelations[i][1]) + "']")[0]).attr('asset-id');
                        rel = duplicateChildRelations[i][0].replace(/\s/g, '');
                        linkSelector1 = "#link-" + uniqueId + "-" + rel + "-" + depth;
                        var result;
                        if (jQuery(d3.select("[inner-text='" + unEscape(duplicateChildRelations[i][0]) + "'][depth='" + depth + "']")[0])[0]) {
                            assetName = jQuery(d3.select("[inner-text='" + unEscape(duplicateChildRelations[i][0]) + "'][depth='" + depth + "']")[0]).attr('parent-list');
                        }

                        assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(assetName) + "']")[0]).attr('asset-id');
                        linkSelector2 = "#link-" + assetNameUniqueId + "-" + rel + "-" + depth;
                        highlightLinks(linkSelector1);
                        highlightLinks(linkSelector2);
                        jQuery(d3.selectAll("[inner-text='" + unEscape(duplicateChildRelations[i][0]) + "'][depth='" + depth + "']")[0][0]).children().css({
                            "fill": "#fda93f",
                            "stroke": "#fda93f"
                        });

                    }
                }
            }

            //forward relation highlight

            var childList = jQuery(node).attr("child-list");
            var childListArray = childList.split('-');
            var forwardDepth = jQuery(node).attr("depth");
            forwardDepth = parseInt(forwardDepth) + 1;
            uniqueId = jQuery(node).attr("asset-id");


            for (var i = 0; i < childListArray.length - 1; i++) {

                var linkSelector1 = "#link-" + uniqueId + "-" + childListArray[i].replace(/\s/g, '') + "-" + forwardDepth;
                assetName = jQuery(d3.selectAll("[inner-text='" + unEscape(childListArray[i]) + "'][depth='" + forwardDepth + "'][parent-list='" + unEscape(hoveredNode) + "']")[0]).attr('child-list');
                var assetNameArray = [];
                if (assetName) {
                    assetNameArray = assetName.split('-');
                }

                for (var j = 0; j < assetNameArray.length - 1; j++) {

                    assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(assetNameArray[j]) + "']")[0]).attr('asset-id');
                    linkSelector2 = "#link-" + assetNameUniqueId + "-" + childListArray[i].replace(/\s/g, '') + "-" + forwardDepth;
                    highlightLinks(linkSelector2);
                    jQuery(d3.selectAll("[inner-text='" + unEscape(childListArray[i]) + "'][depth='" + forwardDepth + "'][parent-list='" + unEscape(hoveredNode) + "']")[0][0]).children().css({
                        "fill": "#fda93f",
                        "stroke": "#fda93f"
                    });
                }
                highlightLinks(linkSelector1);

                for (var key in duplicateChildRelationsArray) {
                    var depth = parseInt(key) + 1;
                    duplicateChildRelations = duplicateChildRelationsArray[key];

                    for (k = 0; k < duplicateChildRelations.length; k++) {

                        var hereParent = duplicateChildRelations[k][2].parent.uniqueIdentifier;
                        if (childListArray[i] == duplicateChildRelations[k][0] && depth == forwardDepth) {

                            var d = depth + 1;

                            if (hoveredNode == hereParent) {

                                assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(duplicateChildRelations[k][1]) + "']")[0]).attr('asset-id');
                                linkSelector2 = "#link-" + assetNameUniqueId + "-" + duplicateChildRelations[k][0].replace(/\s/g, '') + "-" + depth;
                                highlightLinks(linkSelector2);
                                jQuery(d3.selectAll("[inner-text='" + unEscape(duplicateChildRelations[k][0]) + "'][depth='" + depth + "'][parent-list='" + hereParent + "']")[0][0]).children().css({
                                    "fill": "#fda93f",
                                    "stroke": "#fda93f"
                                });
                            }
                        }
                    }
                }
            }
        } //end of highlightpath

    findCIType = function(ci_type) {
        if (ci_type == "department" || ci_type == "agent" || ci_type == "requester") {
            return ci_type;
        } else {
            return "item";
        }
    }


    redrawTree = function(options) {
        jQuery(".node-container-div").hide('fast', function() {
            jQuery(".node-container-div").remove();
        });
        jQuery(".dynamic-doubletree-container svg").remove();
        jQuery(".dynamic-doubletree-container").interactiveAssetMap(options);
    }


}; //end of pluginstart

//handling events

jQuery(document).on('mouseover', ".dynamic-doubletree-container .node-container-div", function() {

    if (jQuery(this).hasClass("root")) {
        jQuery(this).children(".add-new-child").show();
        var childList = jQuery(this).attr("child-list");
        var childListArray = childList.split('-');
        var forwardDepth = "0";
        forwardDepth = parseInt(forwardDepth) + 1;
        uniqueId = jQuery(this).attr("asset-id");

        for (var i = 0; i < childListArray.length - 1; i++) {

            var linkSelector1 = "#link-" + uniqueId + "-" + childListArray[i].replace(/\s/g, '') + "-" + forwardDepth;
            assetName = jQuery(d3.select("[inner-text='" + unEscape(childListArray[i]) + "'][depth='" + forwardDepth + "']")[0]).attr('child-list');
            var assetNameArray = assetName.split('-');


            for (var j = 0; j < assetNameArray.length - 1; j++) {
                assetNameUniqueId = jQuery(d3.select("[unique-identifier='" + unEscape(assetNameArray[j]) + "']")[0]).attr('asset-id');
                linkSelector2 = "#link-" + assetNameUniqueId + "-" + childListArray[i].replace(/\s/g, '') + "-" + forwardDepth;
                highlightLinks(linkSelector2);
                jQuery(d3.selectAll("[inner-text='" + unEscape(childListArray[i]) + "'][depth='" + forwardDepth + "']")[0][0]).children().css({
                    "fill": "#fda93f",
                    "stroke": "#fda93f"
                });
            }
            highlightLinks(linkSelector1);
        }
    } else {
        jQuery(this).children(".hover-button-container").show();
        highlightPath(this);
    }

}); //end of highlight hover

// minor mouse events

//highlight on button check
jQuery(document).on('change', ".bulk-asset-checkbox", function() {
        if (jQuery(this).prop("checked")) {
            jQuery("#bulk-update-btn").removeAttr("disabled");
            jQuery(this).parents().find(".bulk_relationship_dropdown").first().show().addClass("select2-container-active");
            jQuery(this).parents().find(".hyphen-placeholder").first().hide();
        } else {
            var checkBoxFlag = false;
            jQuery(this).parents().find(".bulk_relationship_dropdown").first().hide().addClass("select2-container-active");
            jQuery(this).parents().find(".hyphen-placeholder").first().show();
            jQuery('.bulk-asset-checkbox').each(function() {
                if (jQuery(this).prop("checked")) {
                    checkBoxFlag = true;
                }
            });
            if (!checkBoxFlag) {
                jQuery("#bulk-update-btn").attr("disabled", "true");
            }
        }
    })
    //reset path properties to default

jQuery(document).on('mouseout', ".dynamic-doubletree-container .node-container-div", function() {
    d3.selectAll(".link").attr("marker-end", "url(#arrow)");
});


jQuery(document).on('mouseout', ".dynamic-doubletree-container .node-container-div", function() {
    jQuery(this).children(".hover-button-container").hide();
    if (jQuery(this).hasClass("root")) {
        jQuery(this).children(".add-new-child").hide();
    }
    d3.selectAll("path").style("stroke", "#8dd6df");
    d3.selectAll("circle").style("stroke", "#8dd6df").style("fill", "#8dd6df");
});

//quick add relationship popup

jQuery(document).on('click', ".add-new-child", function(event) {

    validationFlagQuickAdd = false;
    jQuery("#error_message").hide();
    jQuery("#relationship-types").select2("val", "");

    if (!addDialogFlag) {
        addDialogFlag = true;
        jQuery.ajax({
            url: "/cmdb/items/quick_associate_dialog",
            type: "get",
            beforeSend: function() {
                jQuery("#add-new-asset-dialog").append("<div class='loading-box'></div>");
            },
            success: function(data) {
                jQuery("#add-new-asset-dialog").html(data);
                jQuery("#error_message").hide();
                jQuery('#search-ci-type').select2('focus');
            },
            error: function(XMLHttpRequest, textStatus, errorThrown) {
                console.log("Status: " + textStatus);
                console.log("Error: " + errorThrown);
            }
        });
    }

    jQuery("#search-ci-type").select2("val", "");
    jQuery('#search-ci-type').select2('focus');
    var targetNode = jQuery(this).closest(".node-container-div");
    global_targetNode = jQuery(this).closest(".node-container-div");
    global_targetNode.addClass("highlight");
    global_clickedNode = targetNode.attr("asset-id");
    global_CiType = targetNode.attr("ci-type");

    //hide self
    var nodeName = targetNode.attr("node-name");
    jQuery(document).on('keyup', ".select2-input", function(event) {
        jQuery(".select2-result").each(function(selectValue) {
            if (jQuery(this).text() == nodeName) {
                jQuery(this).hide();
            }
        });
    });

    jQuery(".add-new-asset-pane").show('fast').css({
        top: event.pageY - 100,
        left: event.pageX
    });

    jQuery('body').animate({
        scrollLeft: jQuery("#add-new-asset-dialog").position().left - (jQuery(window).width() / 2 - 200),
        scrollTop: jQuery("#add-new-asset-dialog").position().top - (jQuery(window).height() / 2 - 80),
    }, 500);

    return false;
});

//cancel quick add
jQuery(document).on('click', "#add-new-asset-cancel", function(event) {
    event.preventDefault();
    jQuery(".add-new-asset-pane").hide();

});

jQuery(document).mouseup(function(e) {
    var container = jQuery("#view-asset-details,#add-asset-batch");
    if (!container.is(e.target) && container.has(e.target).length === 0) {
        container.hide();
    }
    jQuery(".node-container-div[asset-id='" + global_clickedNode + "']").removeClass("highlight");
});

jQuery(document).on('click', "#close-pane-asset-details", function() {
    jQuery("#view-asset-details").effect('slide', { direction: 'right', mode: 'hide' }, 500);
});

//major interactions and mouse events

//view asset details

//root
jQuery(document).on('click', ".node-container-div.root", function() {
    var targetNode = jQuery(this);
    global_clickedNode = targetNode.attr("asset-id");
    var ci_type = targetNode.attr("ci-type");
    global_CiType = targetNode.attr("ci-type");
    targetNode.addClass("highlight");
    var itemid = targetNode.attr("asset-id");
    var ci_params = findCIType(ci_type);

    var headerString = "<div class='pane-header larger-text'>";
    headerString += "<span id='ci-type-name'> </span>Loading Details...<span id='pane-header-asset-name' class='blue-text'></span>";
    headerString += "<button id='close-pane-asset-details' class='pull-right close-pane'><span class='ficon-close-pane'></span></button></div>";
    headerString += "<div class='loading-box'></div>";
    jQuery("#view-asset-details").empty();
    jQuery('#view-asset-details').html(headerString);
    jQuery("#view-asset-details").effect('slide', { direction: 'right', mode: 'show' }, 500);
    jQuery.ajax({
        url: "/cmdb/items/get_asset_details",
        success: function(data) {
            jQuery("#view-asset-details").html(data);
        },
        data: {
            obj_id: itemid,
            obj_type: ci_params
        },
        error: function(XMLHttpRequest, textStatus, errorThrown) {
            console.log("Status: " + textStatus);
            console.log("Error: " + errorThrown);
        }
    });
    return false;
});


jQuery(document).on('click', ".view-asset-details", function() {

    var targetNode = jQuery(this).closest(".node-container-div");
    global_clickedNode = targetNode.attr("asset-id");
    var ci_type = targetNode.attr("ci-type");
    global_CiType = targetNode.attr("ci-type");
    jQuery(".node-container-div[asset-id='" + global_clickedNode + "'][ci-type='" + global_CiType + "']").addClass("highlight");
    var itemid = targetNode.attr("asset-id");
    var ci_params = findCIType(ci_type);
    var offset = targetNode.offset();
    jQuery('body').animate({
        scrollLeft: offset.left + 100 - (jQuery(window).width() / 2),
        scrollTop: offset.top - (jQuery(window).height() / 2)
    }, 500);

    var headerString = "<div class='pane-header larger-text'>";
    headerString += "<span id='ci-type-name'> </span>Loading Details...<span id='pane-header-asset-name' class='blue-text'></span>";
    headerString += "<button id='close-pane-asset-details' class='pull-right close-pane'><span class='ficon-close-pane'></span></button></div>";
    headerString += "<div class='loading-box'></div>";
    jQuery("#view-asset-details").empty();
    jQuery('#view-asset-details').html(headerString);
    jQuery("#view-asset-details").effect('slide', { direction: 'right', mode: 'show' }, 500);

    jQuery.ajax({
        url: "/cmdb/items/get_asset_details",
        success: function(data) {
            jQuery("#view-asset-details").html(data);
        },
        data: {
            obj_id: itemid,
            obj_type: ci_params
        },
        error: function(XMLHttpRequest, textStatus, errorThrown) {
            console.log("Status: " + textStatus);
            console.log("Error: " + errorThrown);
        }
    });
    return false;
});

//expand action

jQuery(document).on('click', ".node-container-div", function() {
    if (jQuery(this).hasClass("clicked") || jQuery(this).attr("data-caret") != "true" || jQuery(this).attr("deleted") == "true") {
        return false;
    } else {
        jQuery(this).addClass("clicked");
    }

    global_targetNode = jQuery(this);
    var targetNode = jQuery(this);
    targetNode.addClass("loading-box");
    var assetid = targetNode.attr("asset-id");
    var ci_type = targetNode.attr("ci-type");
    var clickedNode = targetNode.find('span').text();
    var depth = targetNode.attr("depth");
    var hasChild = targetNode.attr("has-child");
    var asset_type = findCIType(ci_type);
    jQuery(this).find("i").css("visibility", "hidden");

    if (hasChild == "false") {
        jQuery.ajax({
            url: "/cmdb/items/get_child_relationship",
            type: "get",
            success: function(data) {
                jQuery(this).removeClass("clicked");
                if (data) {
                    attachNewChild(data, false, clickedNode, depth, assetid, targetNode);
                } else {
                    targetNode.removeClass("loading-box");
                    jQuery(this).find("i").css("visibility", "visible");
                }
            },
            data: {
                obj_id: assetid,
                obj_type: asset_type
            },
            error: function(XMLHttpRequest, textStatus, errorThrown) {
                console.log("Status: " + textStatus);
                console.log("Error: " + errorThrown);
            }
        });
    } else {
        targetNode.removeClass("loading-box");
        jQuery(this).find("i").css("visibility", "visible");
        jQuery(this).removeClass("clicked");
    }
});


jQuery(document).on('change', "#search-ci-type,#relationship-types", function() {
    if (validationFlagQuickAdd) {
        if (!jQuery("#search-ci-type").val() || !jQuery("#relationship-types").val()) {
            jQuery("#error_message").show();
        } else {
            jQuery("#error_message").hide();
        }
    }
    // validationFlagQuickAdd = false;
});

// save newly added child - quick addition

jQuery(document).on('click', "#add-new-asset-save", function(e) {
    validationFlagQuickAdd = true;
    e.preventDefault();
    var type_id = [];
    if (jQuery("#search-ci-type").val() != "") {
        type_id.push(jQuery("#search-ci-type").val());
    }
    var newCI = jQuery("#search-ci-type option:selected").text();
    var type = "ci_type";
    var showList = "true";
    var relationship_id = jQuery("#relationship-types").val();
    var relationship_name;

    if (type_id.length <= 0 || !relationship_id) {
        jQuery("#error_message").show();
        return false;
    }



    relationship_name = jQuery("#relationship-types").select2('data').text;
    relationship_name = relationship_name.substring(0, relationship_name.indexOf('-') - 1);
    var relationship_type;
    if (jQuery.inArray(relationship_name, forwardRelations) != -1) {
        relationship_type = "forward_relationship";
    } else if (jQuery.inArray(relationship_name, inverseRelations) != -1) {
        relationship_type = "backward_relationship";
    }

    var display_id = global_clickedNode;
    var targetNode = global_targetNode;
    var item_id = global_targetNode.attr("pk-id");
    var parentNodeName = targetNode.attr('node-name');
    var depth = targetNode.attr("depth");
    var hasChild = targetNode.attr("has-child");
    var ci_type = targetNode.attr("ci-type");
    var asset_type = findCIType(ci_type);
    var add_data = {
        "type": asset_type,
        "type_id": type_id,
        "relationship_type_id": relationship_id,
        "relationship_type": relationship_type,
        "obj_id": display_id,
        "item_id": item_id
    }

    if (type_id && relationship_id) {
        jQuery.ajax({
            url: "/cmdb/items/quick_associate",
            type: "post",
            dataType: "json",
            data: add_data,
            success: function(data) {
                jQuery("#error_message").show();
                jQuery(".add-new-asset-pane").hide();
                if (hasChild != "true") {
                    attachNewChild(data, false, parentNodeName, depth, global_clickedNode, targetNode);
                } else {
                    attachNewChild(data, true, parentNodeName, depth, global_clickedNode, targetNode);
                }
            },
            error: function(XMLHttpRequest, textStatus, errorThrown) {
                console.log("Status: " + textStatus);
                console.log("Error: " + errorThrown);
            }

        });

    } else {
        alert("Select values for Asset and Relationship types");
    }
})

//add more assets

jQuery(document).on('click', "#add-more-assets", function(event) {
    event.preventDefault();
    jQuery("select#ci-type-dropdown option[value='agents']").remove();
    jQuery("select#ci-type-dropdown option[value='requesters']").remove();
    jQuery("select#ci-type-dropdown option[value='departments']").remove();
    jQuery("#bulk-update-relationship").hide();
    jQuery("#more-assets-header").hide();
    jQuery("#bulk_search_input").val("");
    var parentNodeName = jQuery(".node-container-div[asset-id='" + global_clickedNode + "'][ci-type='" + global_CiType + "']").find('span').text();
    jQuery("#right-pane-header").text(parentNodeName);
    jQuery("#error_message").hide();
    var config_item_id = global_clickedNode;
    var ci_type = jQuery('#ci-type-dropdown').val();

    jQuery.ajax({
        url: "/cmdb/items/more_assets",
        type: "get",
        data: {
            ci_type: ci_type
        },
        beforeSend: function() {
            jQuery(".add-new-asset-pane").hide('normal');
            jQuery("#add-asset-batch").effect('slide', { direction: 'right', mode: 'show' }, 500);
            jQuery("#ci_details_table").empty();
            jQuery('.pane-body').append("<div class='loading-box'></div>");
        },
        success: function(data) {
            jQuery('.pane-body .loading-box').remove();
            jQuery("#ci_details_table").html(data);
            jQuery("[data-ellipsis=true]").each(function() {
                if (jQuery(this).is(':visible')) {
                    var ele = jQuery(this)[0];
                    var title = jQuery(ele).text();
                    if (!jQuery(ele).attr("title"))
                        jQuery(ele).attr("title", title);
                    if (!isEllipsisActive(ele)) {
                        jQuery(ele).removeAttr('title');
                        if (ele._tippy) ele._tippy.destroy();
                    } else {
                        if (!ele._tippy) {
                            tippy(ele, { content: title });
                        } else {
                            ele._tippy.setContent(title);
                        }
                    }
                }
            });

            if (findCIType(global_CiType) == "item") {
                jQuery("#ci_items_table").find("tr.row_item_" + config_item_id).hide();
            }
            jQuery("#more-assets-header").show();
            jQuery("#bulk_search_input").focus();

            if (global_CiType != "agent" && global_CiType != "requester" && global_CiType != "department") {
                jQuery("select#ci-type-dropdown option:last").before("<option value='agents' data-type='others'>Agents</option><option value='requesters' data-type='others'>Requesters</option><option value='departments' data-type='others'>Departments</option>");
            }
        },
        error: function(XMLHttpRequest, textStatus, errorThrown) {
            console.log("Status: " + textStatus);
            console.log("Error: " + errorThrown);
        }
    });
});

//bulk addition

jQuery(document).on('change', '#ci-type-dropdown', function() {

    jQuery("#bulk_search_input").val("");
    var ci_type_id = jQuery(this).val();
    var config_item_id = global_clickedNode;
    var add_data;

    if (ci_type_id == "agents" || ci_type_id == "requesters" || ci_type_id == "departments") {
        add_data = {
            "option": ci_type_id,
            "fullscreen": true
        };
    } else {
        add_data = {
            "ci_type": ci_type_id,
            "fullscreen": true
        };
    }

    jQuery('.pane-body .loading-box').remove();

    if (ci_type_id && config_item_id) {
        jQuery.ajax({
            url: "/cmdb/items/fetch_selected_ci_items",
            type: "get",
            data: add_data,
            beforeSend: function() {
                jQuery('.pane-body').append("<div class='loading-box'></div>");
                jQuery("#ci_details_table").empty();
            },
            success: function(data) {
                jQuery('.pane-body .loading-box').remove();
                jQuery("#ci_details_table").html(data);
                jQuery("[data-ellipsis=true]").each(function() {
                    if (jQuery(this).is(':visible')) {
                        var ele = jQuery(this)[0];
                        var title = jQuery(ele).text();
                        if (!jQuery(ele).attr("title"))
                            jQuery(ele).attr("title", title);
                        if (!isEllipsisActive(ele)) {
                            jQuery(ele).removeAttr('title');
                            if (ele._tippy) ele._tippy.destroy();
                        } else {
                            if (!ele._tippy) {
                                tippy(ele, { content: title });
                            } else {
                                ele._tippy.setContent(title);
                            }
                        }
                    }
                });
                if (findCIType(global_CiType) == "item") {
                    jQuery("#ci_items_table").find("tr.row_item_" + config_item_id).hide();
                }

            },
            error: function(XMLHttpRequest, textStatus, errorThrown) {
                console.log("Status: " + textStatus);
                console.log("Error: " + errorThrown);
            }
        });
    }
})

jQuery(document).on('change', '.bulk_relationship_dropdown', function() {

    jQuery(".select2-choice").removeClass("show-error");
    jQuery("#error_message").hide();
});

jQuery(document).on('click', '#add-bulk-asset-save', function(event) {

    jQuery("#error_message").hide();
    var selectedRelations = [];
    var selectedRelationsName = [];
    var errorFlag = false;
    jQuery(".bulk_relationship_dropdown").each(function(item, i) {
        if (jQuery(this).val() != "") {
            selectedRelations.push(jQuery(this).val());
            selectedRelationsName.push(jQuery(this).select2('data').text);
        }
    })
    var selectedAssetIds = [];

    jQuery(".check_box_container_new :checked").each(function() {
        selectedAssetIds.push(jQuery(this).val());

    })

    jQuery(".check_box_container_new :checked").each(function() {
        var cb = jQuery(this);
        if (cb.closest('tr').find('input.bulk_relationship_dropdown').val() == "") {
            cb.closest('tr').find('.bulk_relationship_dropdown .select2-choice').addClass("show-error");
            errorFlag = true;
        }
    })
    jQuery("#error_message").show();
    if (errorFlag) {
        return false;
    }
    var $targetElement = jQuery(".node-container-div[asset-id='" + global_clickedNode + "'][ci-type='" + global_CiType + "']");
    var depth = $targetElement.attr("depth");
    var parentNodeName = $targetElement.find('span').text();
    var ci_type = $targetElement.attr("ci-type");
    var asset_type = findCIType(ci_type);
    var forwardFlag;
    var preData = [];
    var hasChild = $targetElement.attr("has-child");
    for (i = 0; i < selectedRelationsName.length; i++) {
        if (jQuery.inArray(selectedRelationsName[i].substring(0, selectedRelationsName[i].indexOf("-") - 1), forwardRelations) != -1 || jQuery.inArray(selectedRelationsName[i], forwardRelations) != -1) {
            forwardFlag = true;
        } else if (jQuery.inArray(selectedRelationsName[i].substring(0, selectedRelationsName[i].indexOf("-") - 1), inverseRelations) != -1 || jQuery.inArray(selectedRelationsName[i], inverseRelations) != -1) {
            forwardFlag = false;
        }
        var obj = {
            "rel_id": selectedRelations[i],
            "forward_flag": forwardFlag,
            "asset_id": selectedAssetIds[i]

        }
        preData.push(obj);
    }
    var addData = [];
    var rels = {};
    preData.forEach(function(item) {
        var relForward = item.rel_id + "===" + item.forward_flag;

        if (!rels[relForward]) {
            rels[relForward] = [];
        }
        rels[relForward].push(item);
    });
    addData = Object.keys(rels).map(function(key) {
        var item = rels[key][0];
        var assets = rels[key].map(function(value) {
            return value.asset_id;
        });
        return {
            rel_id: item.rel_id,
            forward_flag: item.forward_flag,
            asset_id: assets
        };
    });
    var finalData = [];
    var relData = [];

    addData.forEach(function(item) {
        var finalDataItem = [];
        finalDataItem = [item.forward_flag, item.asset_id];
        relData.push(item.rel_id)
        finalData.push(finalDataItem);
    })

    var association_type;
    if (jQuery("#ci-type-dropdown :selected").attr("data-type") == "ci_type") {
        association_type = "item";
    } else {
        association_type = jQuery("#ci-type-dropdown").select2().attr("value");
        association_type = association_type.slice(0, -1);
    }

    var ci_type;
    ci_type = findCIType(global_CiType);
    var sendData = {
        "association_type": association_type,
        "obj_type": ci_type,
        "obj_id": global_clickedNode,
        "rel_data": relData,
        "assoc_data": finalData
    };

    jQuery.ajax({
        url: "/cmdb/items/bulk_associate",
        type: "POST",
        data: ItilUtil.protoJSONStringify(sendData),
        dataType: "text",
        contentType: 'application/json',
        success: function(data) {

            jQuery("#add-asset-batch").hide("normal");
            data = JSON.parse(data);
            if (hasChild != "true") {
                attachNewChild(data, false, parentNodeName, depth, global_clickedNode, $targetElement);
            } else {
                attachNewChild(data, true, parentNodeName, depth, global_clickedNode, $targetElement);
            }

        },
        error: function(XMLHttpRequest, textStatus, errorThrown) {
            console.log("Status: " + textStatus);
            console.log("Error: " + errorThrown);
        }
    });


})

//zoom interactions
var currentZoom = 1;
jQuery(document).on('click', "#btn_ZoomIn", function() {
    if (currentZoom < 1.5) {
        jQuery('#dynamic-doubletree-container').animate({ 'zoom': currentZoom += .1 }, 'fast');
        var zoomNormalised = Math.round(currentZoom * 10) / 10;
        if (zoomNormalised == 1.4) {
            jQuery(".name-container").css({
                top: '25%'
            })
        } else if (zoomNormalised == 1.0) {
            jQuery(".name-container").css({
                top: '20%'
            })
        }
    }
})
jQuery(document).on('click', "#btn_ZoomOut", function() {
    if (currentZoom > 0.8) {
        jQuery('#dynamic-doubletree-container').animate({ 'zoom': currentZoom -= .1 }, 'fast');
        var zoomNormalised = Math.round(currentZoom * 10) / 10;
        if (zoomNormalised == 0.9) {
            jQuery(".name-container").css({
                top: '15%'
            })
        } else if (zoomNormalised == 1.0) {
            jQuery(".name-container").css({
                top: '20%'
            })
        }
    }
})
jQuery(document).on('click', "#btn_ZoomReset", function() {
    currentZoom = 0.9;
    jQuery('#dynamic-doubletree-container').animate({ 'zoom': 0.9 }, 'fast');
    jQuery(".name-container").css({
        top: '20%'
    })
})

//random events

jQuery(document).on('change', "#bulk_addition_select_all", function() {
    jQuery(".check_box_container_new input[type=checkbox]").prop("checked", jQuery(this).prop("checked"));
    if (jQuery(this).prop("checked")) {
        jQuery("#bulk-update-btn").removeAttr("disabled");
        jQuery(".select2-container.bulk_relationship_dropdown").show().addClass("select2-container-active");
        jQuery(".hyphen-placeholder").hide();
    } else {
        jQuery("#bulk-update-btn").attr("disabled", true);
        jQuery(".select2-container.bulk_relationship_dropdown").hide();
        jQuery(".hyphen-placeholder").show();
    }
})
jQuery(document).on('click', "#bulk-update-btn", function(event) {
    event.preventDefault();
    if (jQuery(this).attr("disabled") == "disabled") {
        return false;
    }
    jQuery("#bulk-update-relationship").toggle('slide', { direction: 'up' }, 200);
});
jQuery(document).on('click', ".asset-info-tab li", function() {
    jQuery(this).addClass("selected").siblings().removeClass("selected");
    jQuery("#" + this.id + "-detail").addClass("show").siblings().removeClass("show");

});
//hide bulk dropdown on outside click
jQuery(document).on('click', "#add-asset-batch", function(event) {
    if (event.target.id != "bulk-update-btn") {
        jQuery("#bulk-update-relationship").hide();
    }
});

//escape quotes
var unEscape = function(targetString) {
    res = targetString.replace(/'/g, "&apos;");
    return res;
}

var doEscape = function(targetString) {
    res = targetString.replace(/&apos;/g, "'");
    return res;
}

var removeItemFromArray = function(targetArray, targetId) {
    targetArray = jQuery.grep(targetArray, function(value) {
        return value != targetId;
    });
    return targetArray;
}

var isEllipsisActive = function(e) {
    return e.offsetWidth < e.scrollWidth;
};

var newDiagonal = d3.svg.diagonal()
    .source(function(d) {
        return {
            "x": d[0].y,
            "y": d[0].x
        };
    })
    .target(function(d) {
        return {
            "x": d[1].y,
            "y": d[1].x
        };
    })
    .projection(function(d) {

        return [d.y, d.x];
    });
