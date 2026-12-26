const handler=require("../../_routes/auth.js");
module.exports=function(req,res){req.query={...(req.query||{}),action:"profile"};return handler(req,res);};
