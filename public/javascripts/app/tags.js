(function($){
$(document).ready(function(){
    var $clear_text = $('#tag-search-form .clear-text'),
        $tag_search = $("#tag-search");
    var position = {
        of: "body" 
        };

    $tag_search.autocomplete({
        source: function( request, response ) {
            $.ajax({
                url: fetchUrl("/tags/autocomplete"),
                data: { v: request.term },
                success: function(data) {
                    results =  data.results;
                    if (data.results.length === 0) {
                        data.results.push({"id":"0", "value": TAGS_INDEX.no_results })
                    }
                    response(
                        $.map( data.results, function(item) {
                            return { label: item.id, value: item.value }
                        })
                    );
                }
            });
        },
        minLength: 1,
        select: function( event, ui ) {
            if(ui["item"].label !== "0") {
                var id = ui["item"].label.split("-")[0];
                window.location = fetchUrl("/tags?tag_id=") + id;
            }
        },
        open: function(event, ui){
            $(this).removeClass('ui-corner-all');
            $(".ui-menu").addClass("tag-search-results");
            $clear_text.removeClass("hide").addClass("clear-search-results");

        }
    }).data("ui-autocomplete")._renderItem = function(ul, item) {
        return $( "<li></li>" )
            .data("ui-autocomplete-item", item )
            .append( "<a>" + item.value + "</a>" )
            .appendTo( ul );
    };

    $clear_text.on("click",function(e){
        if($(this).hasClass("clear-search-results")) {
            e.preventDefault();
            $tag_search.val("");
            $clear_text.addClass('hide');
        }
    });

    // Close icon functionality for new search container
    $('.close-icon').on("click", function(e){
        e.preventDefault();
        e.stopPropagation();
        $tag_search.val("");
        $(this).hide();
    });

    // Show/hide close icon based on input value
    $tag_search.on("input", function(){
        var searchValue = $(this).val();
        if(searchValue.length > 0){
            $('.close-icon').show();
        } else {
            $('.close-icon').hide();
        }
    });

    var sort = TAGS_INDEX.sort.split("_");
    $("a[data-wf-order-type="+sort[1]+"]").attr("id","current_order_type");
    var order = $("a[data-wf-order="+sort[0]+"]");
    order.attr("id","current_order");
    $('.current_sort').html(order.html());
    $("#current_order_type").prepend('<span class="icon ticksymbol order"></span>');
    $("#current_order").prepend('<span class="icon ticksymbol ordertype"></span>');


    if($tag_search.val().length === 0){
        $(".clear-text").addClass("hide");
    }

    // Remove all event handlers in the ".tag_index" namespace
    $('.tag-list').off('.tag_index');

    $('.tag-list').on('click.tag_index', '#tag-select-all', function(e) {
      $("#tags-expanded input[type=checkbox]")
            .prop("checked", $(this).prop("checked"))
            .trigger('change');
    });

    $('.tag-list').on('click.tag_index', '.tag_sort', function(e) {
        e.preventDefault();

        $("#tags-list").html("<div class='sloading loading-small loading-block'></div>");
        $('.current_sort').html($(this).html());
        $('#current_order').removeAttr("id");
        $(this).attr("id","current_order");
        if ($(this).data("wf-order") === "activity") {
            $("a[data-wf-order-type='desc']").trigger("click");
        }
        else {
            $("a[data-wf-order-type='asc']").trigger("click");
        }
    });

    $('.tag-list').on('click.tag_index', '.tag_sort_type', function(e) {
        e.preventDefault();
        $("#tags-list").html("<div class='sloading loading-small loading-block'></div>");
        $("#current_order_type").removeAttr("id");
        $(this).attr("id","current_order_type");
        tag_sort();
    });

    $('.tag-list').on('change', 'tbody tr :checkbox', function() {
        var $checked = $('.table tbody tr :checkbox:checked');
        $("#tag-select-all").prop('checked', $checked.length === $('.table tbody tr :checkbox').length);
        $('#tag-delete').prop('disabled', $checked.length === 0);
    });


    $('.tag-list').on('click.tag_index', '#tag-delete', function(e) {

        //TODO:DIALOG remove dialog and convert to Bootstrap dialog
        $( "#tag-delete-confirm" ).dialog({
            resizable: false,
            width: 424,
            modal: true,
            position: position,
            buttons: {
                "Cancel": {
                    text:I18n.t('js_translations.cancel'),
                    class:"btn",
                    click:function() {
                        $( this ).dialog( "close" );
                    }
                },
                "Delete Tags": {
                    text:I18n.t('js_translations.delete_tags'),
                    class:"btn btn-primary",
                    click:function() {
                        var form = $("#tags-expanded");
                        form.submit();
                        $( this ).dialog( "close" );
                    }
                }
            },
            open: function(e){
                jQuery(".ui-dialog-buttonpane").addClass("button-container");
            }
        });
    });

    var tag_sort = function(){
        $(".ticksymbol").remove();
        $("#current_order_type").prepend('<span class="icon ticksymbol order"></span>');
        $("#current_order").prepend('<span class="icon ticksymbol ordertype"></span>');
        $.ajax({
            url: fetchUrl("/tags"),
            type: "GET",
            dataType: "script",
            data: {
                "sort" : $("#current_order").data("wf-order") + "_" + $("#current_order_type").data("wf-order-type"),
                "name": TAGS_INDEX.name
            }
        });
    };

    $('.tag-list').on('click.tag_index', '.tag_name', function(e) {
       e.preventDefault();
        var tag_id = $(this).parents("tr").data("tagId"),
            $tag_text = $("#tag_text_container_"+tag_id),
            tag_text = $tag_text.children(".textbox");
        $(this).addClass("hide");
        $tag_text.removeClass("hide");
        tag_text.focus();
    });

    $('.tag-list').on('keydown.tag_index', '.tag_text', function(ev) {
        if(ev.keyCode === ItilUtil.KEYS.ENTER){
            ev.preventDefault();
            $(this).trigger("change");
        }
    });

    $('.tag-list').on('click.tag_index', '.edittag', function(e){
        var tag_id = $(this).parents("tr").data("tagId");
        var tag_text = $("#tag_text_container_" + tag_id);
        var $tag_name_id = $("#tag_name_" + tag_id);

        if(!$tag_name_id.hasClass("hide")) {
            $tag_name_id.addClass("hide");
            tag_text.removeClass("hide");
            tag_text.children(".textbox").focus();
        }
    });

    $('.tag-list').on('focusout.tag_index', '.tag_text', function(e){
        e.stopPropagation();
        var this_tag_text = $(this);
        var tag_id = this_tag_text.parents("tr").data("tagId");
        var tag_name_id = $("#tag_name_"+tag_id);

        if(this_tag_text.val() === tag_name_id.data("tagName")
            || this_tag_text.val() === "" || this_tag_text.val() == null ) {
            tag_name_id.removeClass("hide");
            $("#tag_text_container_" + tag_id).addClass("hide");
        }

    });

    $('.tag-list').on('change.tag_index', '.tag_text', function(e) {
        var this_tag_text = $(this);
        var tag_id = this_tag_text.parents("tr").data("tagId");
        var tag_name_id = $("#tag_name_" + tag_id);
        var newTagValue = this_tag_text.val();
        if(!(newTagValue === tag_name_id.data("tagName")
            || newTagValue === ""
            || newTagValue == null)) {
            change_tag_name(tag_id, newTagValue);
        }
    });

    $('.tag-list').on('click.tag_index', '.removetag', function(ev) {

        var tag_association = $(this) ;
        //TODO:DIALOG remove dialog and convert to Bootstrap dialog
        $( "#tag-remove-confirm" ).dialog({
            resizable: false,
            width: 424,
            modal: true,
            position: position,
            buttons: {
                "Cancel": {
                    text: I18n.t('js_translations.cancel'),
                    class:"btn",
                    style:"margin: 5px;",
                    click:function() {
                        $( this ).dialog( "close" );
                    }
                },
                "Remove": {
                    text: I18n.t('js_translations.remove'),
                    class:"btn btn-primary",
                    style:"margin: 5px",
                    click:function() {
                        remove_association(tag_association);
                        $( this ).dialog( "close" );
                    }
                }
            },
            open: function(e){
                jQuery(".ui-dialog-buttonpane").addClass("button-container");
            }
        });
    });

    var remove_association = function(tag_association){

        var count_id = tag_association.parents('td').attr("id")

        //Removing the active Twipsy
        $('.twipsy.in').remove();
        tag_association.remove();

        var this_count_id = $("#"+count_id);
        var tag_type = this_count_id.data("tag-type");
        var tag_id = this_count_id.parents("tr").data("tag-id");
        $.ajax({
            url: fetchUrl("/tags/remove_tag"),
            type: "DELETE",
            data: { tag_id: tag_id, tag_type:tag_type  },
            success: function(status){
                this_count_id
                    .removeClass("count")
                    .addClass("muted disabled")
                    .find(".tag-label a ").replaceWith(count_id.split("_")[0]);
                this_count_id.find(".cnt-label").html("0");
                var tag_total = $("tr#helpdesk_tag_"+tag_id).find(".tags-total-counter").html()-status["tag_uses_removed_count"]
                $("tr#helpdesk_tag_"+tag_id).find(".tags-total-counter").html(tag_total);

            }
        });

    }

    var change_tag_name = function(tag_id,tag_name){
        $.ajax({
            url: fetchUrl("/tags/rename_tags"),
            type: "PUT",
            data: {tag_id:tag_id, tag_name: tag_name  },
            success: function(status){
                if(status["status"] === "existing_tag" ) {
                    //TODO:DIALOG remove dialog and convert to Bootstrap dialog
                    $( "#tag-dialog-confirm" ).dialog({
                        resizable: false,
                        maxHeight:200,
                        width: 424,
                        modal: true,
                        position: position,
                        buttons: {
                            "Cancel": {
                                text:I18n.t('js_translations.cancel'),
                                class:"btn",
                                style:"margin: 5px;",
                                click:function() {
                                    var $tagId = $("#tag_name_" + tag_id);
                                    $("#tag_text_container_"+tag_id)
                                        .addClass("hide")
                                        .children(".textbox")
                                        .val($tagId.data("tagName"));
                                    $tagId.removeClass("hide");
                                    $(this).dialog( "close" );
                                }
                            },
                            "Merge Tags": {
                                text:I18n.t('js_translations.merge_tags'),
                                class:"btn btn-primary",
                                style:"margin: 5px",
                                click:function() {
                                    merge_tags(tag_id,tag_name);
                                    $( this ).dialog( "close" );
                                }
                            }
                        }
                    });
                    jQuery(".ui-dialog-buttonpane").addClass("button-container");
                } else {
                    var tag_name_id = $("#tag_name_" + tag_id);
                    tag_name_id.data("tagName", status["name"]);
                    var name = status["name"];
                    if( status["name"].length > 12) {
                       name = status["name"].slice(0,10) + "...";
                       tag_name_id.addClass("tooltip").attr("title", status["name"]);
                    }
                    tag_name_id.html(name);
                    tag_name_id.removeClass("hide");
                    $("#tag_text_container_"+tag_id).addClass("hide");
                }
            }
        });
    };
    var merge_tags = function(tag_id,tag_name) {
        $.ajax({
            url: fetchUrl("/tags/merge_tags"),
            type: "PUT",
            data: {tag_id: tag_id, tag_name: tag_name },
            success: function(status){
                location.reload();
            }
        });
    };

    var fetchUrl = function(url) {
        return ESM_UTILS.url_generator(TAGS_INDEX.current_ws_id, "/admin"+url);
    };
});
})(jQuery);
