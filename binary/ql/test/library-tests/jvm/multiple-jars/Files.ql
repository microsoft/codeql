import binary

from File f
where f.getBaseName() = "Main.class"
select f.getAbsolutePath().regexpReplaceAll(".*/out/", "")
