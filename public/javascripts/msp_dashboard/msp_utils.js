(function($){
	var $document = $(document)
  $document.ready(function(){

    $document.mouseup(function (e) {
      var $menu = $('#LoggedOptions');
      if(!$menu.is(e.target) && $menu.has(e.target).length === 0 && $menu.data("menu-active") )
      {
        $('#LoggedOptions').hide().data({'menu-active':false});
      }
    });

    $document.on('click', '.nav-trigger', function(){
      $('#LoggedOptions').toggle().data({'menu-active':true});
    });

  });
  
})( jQuery );