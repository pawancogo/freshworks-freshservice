/* Minimap JS

  Required JS files:
    d3v4.js for zooming while scrolling inside map
    jQuery
    jQuery UI draggable
    jQuery UI slider
*/
(function ($){
    $.fn.minimap = function( settings ) {
        var options = $.extend({
            scale_val: $(this).parent().attr('zoom-value') || 1,
            min_scale: 0.4,
            max_scale: 1,
            map_width: 250,
            map_height: 150,
            canvas_obj: $(this),
            stage_obj: $(this).parent(),
            map_container: '#minimap-container',
            vis_area : '#visible-area',
            slider_obj : '#zoom-control',
            map_html: '<div id="minimap-container">'+
                        '<div class="minimap-wrap">'+
                          '<div id="map-area"></div>'+
                          '<div id="map-overlay"></div>'+
                          '<div id="visible-area"></div>'+
                        '</div>'+
                        '<div class="map-actions">'+
                          '<div>'+
                            '<div id="zoom-control"></div>'+
                          '</div>'+
                          '<span id="toggle-map" class="ficon-arrow-up open"></span>'+
                        '</div>'+
                      '</div>',
            remove_attr_from: 'div',
            remove_attr_list: 'id',
            remove_elm_list: '',        
            destroy: false
        }, settings );

        if(options.destroy){
            $(options.map_container).remove();
            options.canvas_obj.css('transform','scale(1)');
            options.stage_obj.attr('zoom-value', 1);
        }
        else
            init();

        function init(){
            if($(options.map_container).length == 0)
                $('body').append(options.map_html);

            options.vis_area = $(options.vis_area);
            options.slider_obj = $(options.slider_obj);

            var w = options.map_width / options.canvas_obj.width(),
                h = options.map_height / options.canvas_obj.height();

            $(options.map_container).show()
                .find('#map-area').html(options.canvas_obj.clone().attr('id','map-content')).find(options.remove_attr_from).removeAttr(options.remove_attr_list).end().find(options.remove_elm_list).remove().end()
                .find('#map-content').css("transform", "scale(" + w + ", " + h + ")");

            attachDragAndZoomEvents();
            adjustMapLayout();
        }

        function adjustMapLayout(){
            options.vis_area.width(options.map_width / ((options.canvas_obj.width() * options.scale_val) / options.stage_obj.width()))
                            .height(options.map_height / ((options.canvas_obj.height() * options.scale_val) / options.stage_obj.height()));
            options.canvas_obj.css("transform", "scale(" + options.scale_val + ")");
            options.stage_obj.trigger('scroll');
        }

        function positionMapArea(el){
            options.vis_area.css({ 'left': el.scrollLeft() * ((options.map_width - options.vis_area.width()) / (options.canvas_obj.width() * options.scale_val - options.stage_obj.width())),
                                'top': el.scrollTop() * ((options.map_height - options.vis_area.height()) / (options.canvas_obj.height() * options.scale_val - options.stage_obj.height())) })
        }

        function attachDragAndZoomEvents(){
            // Update visible area position while scroll
            options.stage_obj.off('scroll').scroll(function(){ positionMapArea($(this)) });

            // jQuery UI draggable
            options.vis_area.draggable({
                containment: "parent",
                scroll: false,
                drag: function(event, ui){
                    options.stage_obj.scrollLeft(ui.position.left * (options.canvas_obj.width() * options.scale_val / options.map_width))
                                    .scrollTop(ui.position.top * (options.canvas_obj.height() * options.scale_val / options.map_height));
                }
            });

            // Attach d3 zoom event for scroll
            var zoomElm = d3.select('#map-overlay'),
            zoomFn = d3.zoom().on('zoom', function(){
                        options.scale_val = d3.event.transform.k;
                        options.slider_obj.slider('option', 'value', d3.event.transform.k);
                        adjustMapLayout();
                        options.stage_obj.attr('zoom-value', d3.event.transform.k);
                    }).scaleExtent([options.min_scale, options.max_scale])
            zoomElm.call(zoomFn);

            // jQuery UI slider
            options.slider_obj.slider({
                orientation: "horizontal",
                range: 'min',
                min: options.min_scale,
                max: options.max_scale,
                value: options.scale_val,
                step: 0.001,
                slide: function(event, ui){
                    options.scale_val = ui.value;
                    adjustMapLayout();
                    zoomElm.call(zoomFn.transform, d3.zoomIdentity.scale(ui.value));
                    options.stage_obj.attr('zoom-value', ui.value);
                }
            });

            // Toggle map
            $('#toggle-map').off('click').click(function(){
                $(this).toggleClass('open').closest('#minimap-container').toggleClass('open');
            });
        }
    };
}(jQuery));