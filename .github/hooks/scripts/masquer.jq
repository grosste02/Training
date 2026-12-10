# Masque les secrets d'un texte avant de l'écrire dans le journal :
# la valeur qui suit un nom sensible, et les jetons dont le format est connu.
def masquer:
  gsub("(?<nom>(api[_-]?key|secret|password|passwd|pwd|token)[\"']?\\s*[:=]\\s*[\"']?)[^\"'\\s;,]{4,}"; "\(.nom)***"; "i")
  | gsub("(?<![A-Za-z0-9_])(?<prefixe>ghp_|github_pat_|AKIA|xox[abprs]-|sk-)[A-Za-z0-9_-]{8,}"; "\(.prefixe)***");

# Les arguments d'un appel d'outil, masqués, en un seul texte d'au plus 2 000 caractères.
def arguments_masques:
  .toolArgs
  | (if type == "string" then (fromjson? // .) else . end)
  | walk(if type == "string" then masquer else . end)
  | (if type == "string" then . else tojson end)
  | .[0:2000];
