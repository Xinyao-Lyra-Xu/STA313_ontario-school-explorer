source('R/data_processing.R');s<-load_school_data()$schools;s<-s[s$year=='2024-2025',]
groups<-list(
 list(board='Toronto DSB',url='https://www.tdsb.on.ca/Elementary-School/School-Choices/French-Programs/Secondary-Programs',names=c('Agincourt','Cedarbrae','Danforth','East York Collegiate','Harbord','Humberside','Lakeshore','Lawrence Park','Leaside','Malvern','Newtonbrook','Oakwood','Richview','York Mills')),
 list(board='York Region DSB',url='https://www2.yrdsb.ca/schools-programs/school-boundaries/secondary-boundaries',names=c('Bill Hogarth','Pierre Elliott Trudeau','Thornlea','Langstaff','Hodan Nalayeh','Woodbridge College')))
rows<-list()
for(g in groups)for(n in g$names){r<-s[s$board_name==g$board & startsWith(s$school_name,n),];if(nrow(r)!=1){print(s[startsWith(s$school_name,n),c('school_id','school_name','board_name')]);stop(n)};rows[[length(rows)+1]]<-data.frame(school_id=r$school_id,school_name=r$school_name,program='French Immersion',snapshot='2026-2027',source_url=g$url,access_date='2026-11-30',caveat='Current official board listing; continuation/admission pathways apply. Not historical program evidence; not a guarantee of admission.')}
write.csv(do.call(rbind,rows),'data/french_immersion_verified.csv',row.names=FALSE,na='')
cat('Verified current listings:',length(rows),'\n')
