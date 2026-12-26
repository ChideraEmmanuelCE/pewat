const handler=require("../../_routes/auth.js");
module.exports=function(req,res){req.query={...(req.query||{}),action:"session"};return handler(req,res);};
