
Helpdesk.monitorTakeItButtons = function(){
    Event.observe('pages', 'click', function(event){
        if(FS_Element.classList.contains(event.target, 'accept-button')){
            var form = $('accept-form');
            form.action = FS_Element.readAttribute(event.target, 'action');
            form.submit();
            event.preventDefault();
        }
    });
}
