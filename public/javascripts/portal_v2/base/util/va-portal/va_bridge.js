window.VABridgeUtils = {
    subscribeMFE: function(callback){
        if(!window.MFEController) return;
        window.MFEController.namespace('vaMfe').subscribe("from_child_react", function(msg) {
            var element = document.querySelector("mfe-application");
            element.removeAttribute('tabindex');
            console.log('Message received from MFE <pre>'+JSON.stringify(msg, null, 2)+'</pre>');
            typeof callback === 'function' && callback(msg);
        });
    },
    publishMessage: function(payload, hidden=false){
        if(!window.MFEController) return;
        
        var publishData = {
            eventName: 'from_app_shell',
            action: {
              type: 'FORWARD_TO_DM',
              sender: 'app shell',
            },
            payload:{
                content: payload,
                hidden
            }
        };

        // if in_colors_and_fonts, dispatch a custom event directly to the MFE
        if (window.PORTAL.in_colors_and_fonts){
            publishData.eventName = 'vaMfe:from_app_shell';
            window.dispatchEvent(new CustomEvent("__mfe_pubsub",{
                detail: publishData
            }))
        } else {
            window.MFEController.namespace('vaMfe').publish(publishData)
        }
    }
}