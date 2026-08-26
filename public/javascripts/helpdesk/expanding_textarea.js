if(!window.Helpdesk) Helpdesk = {};

Object.fs_extend(Helpdesk, {
    expandTextArea: function(textarea){
        if(!textarea.expanded){
            textarea.expanded = true;
            FS_Element.setStyle(textarea, {height: '150px', overflow: "auto" });
			//$(textarea.getAttribute("showDOM")).show();
        }
    },
    monitorTextAreas: function(){
        $$('textarea.expando').each(function(t){
            Event.observe(t, 'focus', function(){
                Helpdesk.expandTextArea(this);
            });            
        });
    }
});

document.observe("dom:loaded", Helpdesk.monitorTextAreas);
