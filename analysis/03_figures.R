# Figure files use base R graphics. PNG copies for Quarto use the same plot functions.
dir.create("figures",showWarnings=FALSE)
ink <- "#142E46"
teal <- "#00796E"
orange <- "#AD4A1B"
grey <- "#636F80"
pale <- "#DFE5E9"
curves <- read.csv("results/time_curves.csv")
dec <- read.csv("results/calibration_deciles.csv")
yields <- read.csv("results/yield_curve.csv")
monthly <- read.csv("results/monthly_100.csv")
axes <- function(xlim,ylim,xt,yt,xlab,ylab,percent=FALSE) {
  plot.new()
  plot.window(xlim,ylim,xaxs="i",yaxs="i")
  abline(h=yt,col=pale)
  axis(1,at=xt,tick=FALSE,line=-0.45)
  axis(2,at=yt,labels=if (percent) paste0(round(yt*100),"%") else yt,
       las=1,tick=FALSE,line=-.25)
  title(xlab=xlab,ylab=ylab)
}
time_plot <- function() {
  axes(c(3,18),c(0,.27),seq(3,18,3),seq(0,.25,.05),"Months since the previous visit",
       "Predicted probability",TRUE)
  for (i in 0:1) {
    x <- subset(curves, prior_critical==i)
    col <- c(ink,orange)[i+1]
    polygon(c(x$gap,rev(x$gap)),c(x$low,rev(x$high)),col=adjustcolor(col,.13),border=NA)
    lines(x$gap,x$p,col=col,lwd=2.8,lty=c(2,1)[i+1])
    sel <- x$gap %in% c(6,12)
    points(x$gap[sel],x$p[sel],pch=16,col=col,cex=1.1)
  }
  legend("bottomright",legend=c("One prior critical violation","No prior critical violation"),
         col=c(orange,ink),lwd=2.8,lty=c(1,2),bty="n",cex=.92)
}
calibration <- function() {
  axes(c(0,.26),c(0,.26),seq(0,.25,.05),seq(0,.25,.05),
       "Mean prediction in each risk group","Observed share",TRUE)
  abline(0,1,lty=2,col=grey,lwd=1.8)
  points(dec$predicted,dec$observed,pch=21,bg=teal,col="white",lwd=1.4,cex=1.65)
  legend("topleft",legend="Perfect calibration",col=grey,lty=2,lwd=1.8,bty="n")
}
yield_plot <- function() {
  axes(c(0,100),c(0,25),c(0,25,50,75,100),seq(0,25,5),"Visits given priority each month",
       "Mean visits with a critical finding")
  for (j in 1:3) {
    k <- c("model","previous","longest")[j]
    lines(c(0,yields$slots),c(0,yields[[k]]),col=c(teal,orange,grey)[j],lty=c(1,2,3)[j],lwd=3)
  }
  legend("topleft",c("Model","Prior critical first","Longest wait first"),
         col=c(teal,orange,grey),lty=c(1,2,3),lwd=3,bty="n",cex=.95)
}
months_plot <- function() {
  plot.new()
  plot.window(c(.65,6.35),c(0,34),xaxs="i",yaxs="i")
  abline(h=seq(0,30,10),col=pale)
  axis(1,1:6,month.abb[7:12],tick=FALSE,line=-.45)
  axis(2,seq(0,30,10),las=1,tick=FALSE,line=-.25)
  title(xlab="2014",ylab="Visits with a critical finding per 100")
  for (j in 1:3) lines(1:6,monthly[[j+1]],col=c(teal,orange,grey)[j],lty=j,lwd=2.6,
                        type="o",pch=c(16,17,15)[j])
  legend("bottomleft",c("Model","Prior critical first","Longest wait first"),
         col=c(teal,orange,grey),lty=1:3,lwd=2.5,horiz=TRUE,bty="n",cex=.9)
}
plots <- list(time=time_plot,calibration=calibration,yield=yield_plot,months=months_plot)
for (name in names(plots)) {
  for (format in c("pdf",if (capabilities("png")) "png")) {
    path <- paste0("figures/",name,".",format)
    if (format=="pdf") pdf(path,width=7.4,height=3.35,pointsize=11,useDingbats=FALSE)
    if (format=="png") png(path,width=7.4,height=3.35,units="in",res=260,pointsize=11)
    par(mar=c(3.35,4.5,.45,1.1),mgp=c(2.2,.7,0),family="sans",col.axis=ink,col.lab=ink,col=ink)
    plots[[name]]()
    dev.off()
  }
}
