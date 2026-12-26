const handler=require("../../_routes/auth.js");
module.exports=function(req,res){req.query={...(req.query||{}),action:"login"};return handler(req,res);};
