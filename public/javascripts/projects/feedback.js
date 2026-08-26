!(function($) {

    window.projectFeedback = {
        bindEvents: function(){
            $(".projects-container #project-feedback-link").on("click",showFeedback);

            $(".projects-container #project-feedback-box-close").on("click",hideFeedback);

            $(".projects-container #project-feedback-btn").on("click",sendFeedback);

            $(".projects-container #project-feedback-msg").on("input propertychange",toggleFeedbackSend);
        }
    }
    
    function showFeedback(){
        $(".projects-container .feedback-box").removeClass("hide");
        toggleFeedbackSend();
        $("#project-feedback-msg").focus();
    };
    function hideFeedback(){
        $(".projects-container .feedback-box").addClass("hide");
    };
    function toggleFeedbackSend(){
        $("#project-feedback-btn").toggleClass("active",($("#project-feedback-msg").val().trim() !==""));
    };
    function sendFeedback(){
        $.ajax({
            type: "POST",
            url: "/projects/timeline_feedback",
            data:{
                "feedback" : $("#project-feedback-msg").val().trim()
            }
        })
        .done(function(response) {
            hideFeedback();
            $(".projects-container #project-feedback-sent").removeClass("hide");
            $("#project-feedback-msg").val("");
            setTimeout(function(){
                $(".projects-container #project-feedback-sent").addClass("hide");
            },2000);
        })
    };
    
})(window.jQuery);
