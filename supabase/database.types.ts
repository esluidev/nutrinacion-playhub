// Generado con `npm run db:types` (Supabase local levantado). No editar a mano.

export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "public": {
          Tables: {
            "comunidades": {
                  Row: {
                    "created_at": string,"id": number,"nombre": string,"organizacion_id": number
                  }
                  Insert: {
                    "created_at"?: string,"id"?: never,"nombre": string,"organizacion_id": number
                  }
                  Update: {
                    "created_at"?: string,"id"?: never,"nombre"?: string,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "comunidades_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"configuraciones": {
                  Row: {
                    "clave": string,"descripcion": string | null,"id": number,"updated_at": string,"valor": string | null
                  }
                  Insert: {
                    "clave": string,"descripcion"?: string | null,"id"?: never,"updated_at"?: string,"valor"?: string | null
                  }
                  Update: {
                    "clave"?: string,"descripcion"?: string | null,"id"?: never,"updated_at"?: string,"valor"?: string | null
                  }
                  Relationships: [
                    
                  ]
                },"educador_grupo_miembros": {
                  Row: {
                    "educador_grupo_id": number,"educador_id": number,"id": number,"organizacion_id": number
                  }
                  Insert: {
                    "educador_grupo_id": number,"educador_id": number,"id"?: never,"organizacion_id": number
                  }
                  Update: {
                    "educador_grupo_id"?: number,"educador_id"?: number,"id"?: never,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "educador_grupo_miembros_educador_grupo_id_organizacion_id_fkey"
      columns: ["educador_grupo_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "educador_grupos"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "educador_grupo_miembros_educador_id_fkey"
      columns: ["educador_id"]
isOneToOne: false
      referencedRelation: "educadores"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "educador_grupo_miembros_educador_id_organizacion_id_fkey"
      columns: ["educador_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "educadores"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"educador_grupos": {
                  Row: {
                    "activo": boolean,"created_at": string,"descripcion": string | null,"id": number,"nombre": string,"organizacion_id": number
                  }
                  Insert: {
                    "activo"?: boolean,"created_at"?: string,"descripcion"?: string | null,"id"?: never,"nombre": string,"organizacion_id": number
                  }
                  Update: {
                    "activo"?: boolean,"created_at"?: string,"descripcion"?: string | null,"id"?: never,"nombre"?: string,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "educador_grupos_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"educadores": {
                  Row: {
                    "acceso_correo_enviado_en": string | null,"acceso_correo_error": string | null,"acceso_creado_en": string | null,"acceso_expira_en": string | null,"acceso_token": string | null,"activo": boolean,"apellido": string | null,"avatar": string | null,"biografia": string | null,"correo": string,"created_at": string,"deleted_at": string | null,"id": number,"idioma": Database["public"]['Enums']["idioma"],"nombre": string,"organizacion_id": number,"pais": string | null,"profesion": string | null,"telefono": string | null,"tiene_cuenta": boolean | null,"usuario_id": string | null
                  }
                  Insert: {
                    "acceso_correo_enviado_en"?: string | null,"acceso_correo_error"?: string | null,"acceso_creado_en"?: string | null,"acceso_expira_en"?: string | null,"acceso_token"?: string | null,"activo"?: boolean,"apellido"?: string | null,"avatar"?: string | null,"biografia"?: string | null,"correo": string,"created_at"?: string,"deleted_at"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre": string,"organizacion_id": number,"pais"?: string | null,"profesion"?: string | null,"telefono"?: string | null,"tiene_cuenta"?: never,"usuario_id"?: string | null
                  }
                  Update: {
                    "acceso_correo_enviado_en"?: string | null,"acceso_correo_error"?: string | null,"acceso_creado_en"?: string | null,"acceso_expira_en"?: string | null,"acceso_token"?: string | null,"activo"?: boolean,"apellido"?: string | null,"avatar"?: string | null,"biografia"?: string | null,"correo"?: string,"created_at"?: string,"deleted_at"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre"?: string,"organizacion_id"?: number,"pais"?: string | null,"profesion"?: string | null,"telefono"?: string | null,"tiene_cuenta"?: never,"usuario_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "educadores_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "educadores_pais_fkey"
      columns: ["pais"]
isOneToOne: false
      referencedRelation: "paises"
      referencedColumns: ["codigo"]
    }
                  ]
                },"enlaces_de_correo": {
                  Row: {
                    "correo": string,"desde": string,"enviados": number,"ultimo": string
                  }
                  Insert: {
                    "correo": string,"desde": string,"enviados": number,"ultimo": string
                  }
                  Update: {
                    "correo"?: string,"desde"?: string,"enviados"?: number,"ultimo"?: string
                  }
                  Relationships: [
                    
                  ]
                },"grupos_audiencia": {
                  Row: {
                    "abierto": boolean,"activo": boolean,"created_at": string,"descripcion": string | null,"edad_desde": number | null,"edad_hasta": number | null,"id": number,"nombre": string,"organizacion_id": number,"publico_general": boolean
                  }
                  Insert: {
                    "abierto"?: boolean,"activo"?: boolean,"created_at"?: string,"descripcion"?: string | null,"edad_desde"?: number | null,"edad_hasta"?: number | null,"id"?: never,"nombre": string,"organizacion_id": number,"publico_general"?: boolean
                  }
                  Update: {
                    "abierto"?: boolean,"activo"?: boolean,"created_at"?: string,"descripcion"?: string | null,"edad_desde"?: number | null,"edad_hasta"?: number | null,"id"?: never,"nombre"?: string,"organizacion_id"?: number,"publico_general"?: boolean
                  }
                  Relationships: [
                    {
      foreignKeyName: "grupos_audiencia_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"guia_escenas": {
                  Row: {
                    "carpeta": string,"cientifico": Json | null,"consejos": Json | null,"descripcion": Json | null,"guia_id": number,"id": number,"material": Json | null,"mecanica": Json | null,"no_hace": Json | null,"objetivo": Json | null,"orden": number,"pedagogia": Json | null,"preguntas": Json | null,"psicologia": Json | null,"subtitulo": Json | null,"titulo": NonNullable<Json>,"verbo": Json | null
                  }
                  Insert: {
                    "carpeta": string,"cientifico"?: Json | null,"consejos"?: Json | null,"descripcion"?: Json | null,"guia_id": number,"id"?: never,"material"?: Json | null,"mecanica"?: Json | null,"no_hace"?: Json | null,"objetivo"?: Json | null,"orden": number,"pedagogia"?: Json | null,"preguntas"?: Json | null,"psicologia"?: Json | null,"subtitulo"?: Json | null,"titulo"?: NonNullable<Json>,"verbo"?: Json | null
                  }
                  Update: {
                    "carpeta"?: string,"cientifico"?: Json | null,"consejos"?: Json | null,"descripcion"?: Json | null,"guia_id"?: number,"id"?: never,"material"?: Json | null,"mecanica"?: Json | null,"no_hace"?: Json | null,"objetivo"?: Json | null,"orden"?: number,"pedagogia"?: Json | null,"preguntas"?: Json | null,"psicologia"?: Json | null,"subtitulo"?: Json | null,"titulo"?: NonNullable<Json>,"verbo"?: Json | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "guia_escenas_guia_id_fkey"
      columns: ["guia_id"]
isOneToOne: false
      referencedRelation: "guias"
      referencedColumns: ["id"]
    }
                  ]
                },"guias": {
                  Row: {
                    "adaptado_a": Json | null,"created_at": string,"descripcion": Json | null,"id": number,"objetivo": Json | null,"publico": Json | null,"storyboard_id": number,"updated_at": string,"version": string | null
                  }
                  Insert: {
                    "adaptado_a"?: Json | null,"created_at"?: string,"descripcion"?: Json | null,"id"?: never,"objetivo"?: Json | null,"publico"?: Json | null,"storyboard_id": number,"updated_at"?: string,"version"?: string | null
                  }
                  Update: {
                    "adaptado_a"?: Json | null,"created_at"?: string,"descripcion"?: Json | null,"id"?: never,"objetivo"?: Json | null,"publico"?: Json | null,"storyboard_id"?: number,"updated_at"?: string,"version"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "guias_storyboard_id_fkey"
      columns: ["storyboard_id"]
isOneToOne: true
      referencedRelation: "storyboards"
      referencedColumns: ["id"]
    }
                  ]
                },"hogar_perfiles": {
                  Row: {
                    "actualizado": string,"anio": number | null,"avance": Json | null,"avatar": string | null,"creado": string,"eliminado": boolean,"genero": string | null,"id": string,"mes": number | null,"nombre": string | null,"terminados": (string)[],"usuario_id": string
                  }
                  Insert: {
                    "actualizado": string,"anio"?: number | null,"avance"?: Json | null,"avatar"?: string | null,"creado"?: string,"eliminado"?: boolean,"genero"?: string | null,"id": string,"mes"?: number | null,"nombre"?: string | null,"terminados"?: (string)[],"usuario_id": string
                  }
                  Update: {
                    "actualizado"?: string,"anio"?: number | null,"avance"?: Json | null,"avatar"?: string | null,"creado"?: string,"eliminado"?: boolean,"genero"?: string | null,"id"?: string,"mes"?: number | null,"nombre"?: string | null,"terminados"?: (string)[],"usuario_id"?: string
                  }
                  Relationships: [
                    
                  ]
                },"invitaciones": {
                  Row: {
                    "apellido": string | null,"correo_enviado_en": string | null,"correo_error": string | null,"created_at": string,"email": string | null,"estado": Database["public"]['Enums']["estado_invitacion"],"expira_en": string | null,"id": number,"idioma": Database["public"]['Enums']["idioma"],"nombre": string | null,"organizacion_id": number,"role": Database["public"]['Enums']["rol_invitacion"],"titular": boolean,"token": string,"usada_por": number | null
                  }
                  Insert: {
                    "apellido"?: string | null,"correo_enviado_en"?: string | null,"correo_error"?: string | null,"created_at"?: string,"email"?: string | null,"estado"?: Database["public"]['Enums']["estado_invitacion"],"expira_en"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre"?: string | null,"organizacion_id": number,"role": Database["public"]['Enums']["rol_invitacion"],"titular"?: boolean,"token"?: string,"usada_por"?: number | null
                  }
                  Update: {
                    "apellido"?: string | null,"correo_enviado_en"?: string | null,"correo_error"?: string | null,"created_at"?: string,"email"?: string | null,"estado"?: Database["public"]['Enums']["estado_invitacion"],"expira_en"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre"?: string | null,"organizacion_id"?: number,"role"?: Database["public"]['Enums']["rol_invitacion"],"titular"?: boolean,"token"?: string,"usada_por"?: number | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "invitaciones_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "invitaciones_usada_por_fkey"
      columns: ["usada_por"]
isOneToOne: false
      referencedRelation: "perfiles"
      referencedColumns: ["id"]
    }
                  ]
                },"jornadas": {
                  Row: {
                    "created_at": string,"descripcion": string | null,"fecha_fin": string,"fecha_inicio": string,"id": number,"lugar_id": number,"nombre": string,"organizacion_id": number,"programa_id": number | null
                  }
                  Insert: {
                    "created_at"?: string,"descripcion"?: string | null,"fecha_fin": string,"fecha_inicio": string,"id"?: never,"lugar_id": number,"nombre": string,"organizacion_id": number,"programa_id"?: number | null
                  }
                  Update: {
                    "created_at"?: string,"descripcion"?: string | null,"fecha_fin"?: string,"fecha_inicio"?: string,"id"?: never,"lugar_id"?: number,"nombre"?: string,"organizacion_id"?: number,"programa_id"?: number | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "jornadas_lugar_id_organizacion_id_fkey"
      columns: ["lugar_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "lugares"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "jornadas_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "jornadas_programa_id_organizacion_id_fkey"
      columns: ["programa_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "programas"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"lugares": {
                  Row: {
                    "activo": boolean,"comunidad_id": number | null,"created_at": string,"id": number,"nombre": string,"organizacion_id": number
                  }
                  Insert: {
                    "activo"?: boolean,"comunidad_id"?: number | null,"created_at"?: string,"id"?: never,"nombre": string,"organizacion_id": number
                  }
                  Update: {
                    "activo"?: boolean,"comunidad_id"?: number | null,"created_at"?: string,"id"?: never,"nombre"?: string,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "lugares_comunidad_id_organizacion_id_fkey"
      columns: ["comunidad_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "comunidades"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "lugares_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"organizacion_administradores": {
                  Row: {
                    "created_at": string,"id": number,"organizacion_id": number,"perfil_id": number,"titular": boolean
                  }
                  Insert: {
                    "created_at"?: string,"id"?: never,"organizacion_id": number,"perfil_id": number,"titular"?: boolean
                  }
                  Update: {
                    "created_at"?: string,"id"?: never,"organizacion_id"?: number,"perfil_id"?: number,"titular"?: boolean
                  }
                  Relationships: [
                    {
      foreignKeyName: "organizacion_administradores_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organizacion_administradores_perfil_id_fkey"
      columns: ["perfil_id"]
isOneToOne: false
      referencedRelation: "perfiles"
      referencedColumns: ["id"]
    }
                  ]
                },"organizacion_colaboradores": {
                  Row: {
                    "activo": boolean,"created_at": string,"id": number,"organizacion_id": number,"perfil_id": number
                  }
                  Insert: {
                    "activo"?: boolean,"created_at"?: string,"id"?: never,"organizacion_id": number,"perfil_id": number
                  }
                  Update: {
                    "activo"?: boolean,"created_at"?: string,"id"?: never,"organizacion_id"?: number,"perfil_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "organizacion_colaboradores_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organizacion_colaboradores_perfil_id_fkey"
      columns: ["perfil_id"]
isOneToOne: false
      referencedRelation: "perfiles"
      referencedColumns: ["id"]
    }
                  ]
                },"organizacion_licencias": {
                  Row: {
                    "created_at": string,"estado": Database["public"]['Enums']["estado_licencia"],"fecha_fin": string | null,"fecha_inicio": string,"id": number,"notas": string | null,"organizacion_id": number
                  }
                  Insert: {
                    "created_at"?: string,"estado"?: Database["public"]['Enums']["estado_licencia"],"fecha_fin"?: string | null,"fecha_inicio": string,"id"?: never,"notas"?: string | null,"organizacion_id": number
                  }
                  Update: {
                    "created_at"?: string,"estado"?: Database["public"]['Enums']["estado_licencia"],"fecha_fin"?: string | null,"fecha_inicio"?: string,"id"?: never,"notas"?: string | null,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "organizacion_licencias_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"organizaciones": {
                  Row: {
                    "correo": string | null,"created_at": string,"id": number,"logo": string | null,"nombre": string,"paises": (string)[],"telefono": string | null,"tipo_id": number | null,"website": string | null
                  }
                  Insert: {
                    "correo"?: string | null,"created_at"?: string,"id"?: never,"logo"?: string | null,"nombre": string,"paises": (string)[],"telefono"?: string | null,"tipo_id"?: number | null,"website"?: string | null
                  }
                  Update: {
                    "correo"?: string | null,"created_at"?: string,"id"?: never,"logo"?: string | null,"nombre"?: string,"paises"?: (string)[],"telefono"?: string | null,"tipo_id"?: number | null,"website"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "organizaciones_tipo_id_fkey"
      columns: ["tipo_id"]
isOneToOne: false
      referencedRelation: "tipos_organizacion"
      referencedColumns: ["id"]
    }
                  ]
                },"paises": {
                  Row: {
                    "activo": boolean,"bandera": string | null,"codigo": string,"extension": string | null,"id": number,"nombre": NonNullable<Json>,"region": string | null
                  }
                  Insert: {
                    "activo"?: boolean,"bandera"?: string | null,"codigo": string,"extension"?: string | null,"id"?: never,"nombre": NonNullable<Json>,"region"?: string | null
                  }
                  Update: {
                    "activo"?: boolean,"bandera"?: string | null,"codigo"?: string,"extension"?: string | null,"id"?: never,"nombre"?: NonNullable<Json>,"region"?: string | null
                  }
                  Relationships: [
                    
                  ]
                },"perfiles": {
                  Row: {
                    "apellido": string | null,"avatar": string | null,"created_at": string,"email": string | null,"id": number,"idioma": Database["public"]['Enums']["idioma"],"nombre": string | null,"superadmin": boolean,"telefono_movil": string | null,"telefono_oficina": string | null,"usuario_id": string
                  }
                  Insert: {
                    "apellido"?: string | null,"avatar"?: string | null,"created_at"?: string,"email"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre"?: string | null,"superadmin"?: boolean,"telefono_movil"?: string | null,"telefono_oficina"?: string | null,"usuario_id": string
                  }
                  Update: {
                    "apellido"?: string | null,"avatar"?: string | null,"created_at"?: string,"email"?: string | null,"id"?: never,"idioma"?: Database["public"]['Enums']["idioma"],"nombre"?: string | null,"superadmin"?: boolean,"telefono_movil"?: string | null,"telefono_oficina"?: string | null,"usuario_id"?: string
                  }
                  Relationships: [
                    
                  ]
                },"plantillas_correo": {
                  Row: {
                    "activo": boolean,"asunto": NonNullable<Json>,"clave": string,"cta_label": Json | null,"cuerpo": NonNullable<Json>,"id": number,"nombre": string,"updated_at": string
                  }
                  Insert: {
                    "activo"?: boolean,"asunto": NonNullable<Json>,"clave": string,"cta_label"?: Json | null,"cuerpo": NonNullable<Json>,"id"?: never,"nombre": string,"updated_at"?: string
                  }
                  Update: {
                    "activo"?: boolean,"asunto"?: NonNullable<Json>,"clave"?: string,"cta_label"?: Json | null,"cuerpo"?: NonNullable<Json>,"id"?: never,"nombre"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"programas": {
                  Row: {
                    "created_at": string,"descripcion": string | null,"fecha_fin": string,"fecha_inicio": string,"id": number,"nombre": string,"organizacion_id": number
                  }
                  Insert: {
                    "created_at"?: string,"descripcion"?: string | null,"fecha_fin": string,"fecha_inicio": string,"id"?: never,"nombre": string,"organizacion_id": number
                  }
                  Update: {
                    "created_at"?: string,"descripcion"?: string | null,"fecha_fin"?: string,"fecha_inicio"?: string,"id"?: never,"nombre"?: string,"organizacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "programas_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"storyboards": {
                  Row: {
                    "categoria": Database["public"]['Enums']["categoria_storyboard"],"clave": string,"created_at": string,"duracion_min": number | null,"edicion": Database["public"]['Enums']["edicion_storyboard"],"estado_publicacion": Database["public"]['Enums']["estado_publicacion"],"etiquetas": (Database["public"]['Enums']["etiqueta_storyboard"])[],"id": number,"idioma_principal": Database["public"]['Enums']["idioma"],"idiomas": (Database["public"]['Enums']["idioma"])[],"numero_escenas": number,"numero_escenas_hogar": number | null,"organizacion_id": number | null,"paises_disponibles": (string)[],"portada": string | null,"publicado_hogar": boolean,"slug": string,"subcategoria": Database["public"]['Enums']["subcategoria_storyboard"] | null,"titulo": NonNullable<Json>,"updated_at": string,"version_build": string | null
                  }
                  Insert: {
                    "categoria": Database["public"]['Enums']["categoria_storyboard"],"clave": string,"created_at"?: string,"duracion_min"?: number | null,"edicion": Database["public"]['Enums']["edicion_storyboard"],"estado_publicacion"?: Database["public"]['Enums']["estado_publicacion"],"etiquetas"?: (Database["public"]['Enums']["etiqueta_storyboard"])[],"id"?: never,"idioma_principal"?: Database["public"]['Enums']["idioma"],"idiomas"?: (Database["public"]['Enums']["idioma"])[],"numero_escenas"?: number,"numero_escenas_hogar"?: number | null,"organizacion_id"?: number | null,"paises_disponibles"?: (string)[],"portada"?: string | null,"publicado_hogar"?: boolean,"slug": string,"subcategoria"?: Database["public"]['Enums']["subcategoria_storyboard"] | null,"titulo"?: NonNullable<Json>,"updated_at"?: string,"version_build"?: string | null
                  }
                  Update: {
                    "categoria"?: Database["public"]['Enums']["categoria_storyboard"],"clave"?: string,"created_at"?: string,"duracion_min"?: number | null,"edicion"?: Database["public"]['Enums']["edicion_storyboard"],"estado_publicacion"?: Database["public"]['Enums']["estado_publicacion"],"etiquetas"?: (Database["public"]['Enums']["etiqueta_storyboard"])[],"id"?: never,"idioma_principal"?: Database["public"]['Enums']["idioma"],"idiomas"?: (Database["public"]['Enums']["idioma"])[],"numero_escenas"?: number,"numero_escenas_hogar"?: number | null,"organizacion_id"?: number | null,"paises_disponibles"?: (string)[],"portada"?: string | null,"publicado_hogar"?: boolean,"slug"?: string,"subcategoria"?: Database["public"]['Enums']["subcategoria_storyboard"] | null,"titulo"?: NonNullable<Json>,"updated_at"?: string,"version_build"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "storyboards_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"tipos_organizacion": {
                  Row: {
                    "activo": boolean,"codigo": string,"descripcion": Json | null,"id": number,"nombre": NonNullable<Json>,"orden": number
                  }
                  Insert: {
                    "activo"?: boolean,"codigo": string,"descripcion"?: Json | null,"id"?: never,"nombre": NonNullable<Json>,"orden"?: number
                  }
                  Update: {
                    "activo"?: boolean,"codigo"?: string,"descripcion"?: Json | null,"id"?: never,"nombre"?: NonNullable<Json>,"orden"?: number
                  }
                  Relationships: [
                    
                  ]
                },"unidad_estudio_storyboards": {
                  Row: {
                    "id": number,"orden": number,"storyboard_id": number,"unidad_estudio_id": number
                  }
                  Insert: {
                    "id"?: never,"orden": number,"storyboard_id": number,"unidad_estudio_id": number
                  }
                  Update: {
                    "id"?: never,"orden"?: number,"storyboard_id"?: number,"unidad_estudio_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "unidad_estudio_storyboards_storyboard_id_fkey"
      columns: ["storyboard_id"]
isOneToOne: false
      referencedRelation: "storyboards"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "unidad_estudio_storyboards_unidad_estudio_id_fkey"
      columns: ["unidad_estudio_id"]
isOneToOne: false
      referencedRelation: "unidades_estudio"
      referencedColumns: ["id"]
    }
                  ]
                },"unidades_estudio": {
                  Row: {
                    "created_at": string,"descripcion": Json | null,"id": number,"orden": number,"publicada": boolean,"titulo": NonNullable<Json>,"updated_at": string
                  }
                  Insert: {
                    "created_at"?: string,"descripcion"?: Json | null,"id"?: never,"orden"?: number,"publicada"?: boolean,"titulo"?: NonNullable<Json>,"updated_at"?: string
                  }
                  Update: {
                    "created_at"?: string,"descripcion"?: Json | null,"id"?: never,"orden"?: number,"publicada"?: boolean,"titulo"?: NonNullable<Json>,"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"workshop_asignaciones": {
                  Row: {
                    "asistentes_estimados": number | null,"created_at": string,"dispositivos_unidos": number | null,"educador_id": number,"espacio": string | null,"estado": Database["public"]['Enums']["estado_asignacion"],"fecha": string | null,"grupo_audiencia_id": number | null,"hora_fin": string | null,"hora_inicio": string | null,"id": number,"iniciado_en": string | null,"lugar_id": number | null,"organizacion_id": number,"terminado_en": string | null,"workshop_id": number
                  }
                  Insert: {
                    "asistentes_estimados"?: number | null,"created_at"?: string,"dispositivos_unidos"?: number | null,"educador_id": number,"espacio"?: string | null,"estado"?: Database["public"]['Enums']["estado_asignacion"],"fecha"?: string | null,"grupo_audiencia_id"?: number | null,"hora_fin"?: string | null,"hora_inicio"?: string | null,"id"?: never,"iniciado_en"?: string | null,"lugar_id"?: number | null,"organizacion_id": number,"terminado_en"?: string | null,"workshop_id": number
                  }
                  Update: {
                    "asistentes_estimados"?: number | null,"created_at"?: string,"dispositivos_unidos"?: number | null,"educador_id"?: number,"espacio"?: string | null,"estado"?: Database["public"]['Enums']["estado_asignacion"],"fecha"?: string | null,"grupo_audiencia_id"?: number | null,"hora_fin"?: string | null,"hora_inicio"?: string | null,"id"?: never,"iniciado_en"?: string | null,"lugar_id"?: number | null,"organizacion_id"?: number,"terminado_en"?: string | null,"workshop_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_asignaciones_educador_id_fkey"
      columns: ["educador_id"]
isOneToOne: false
      referencedRelation: "educadores"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "workshop_asignaciones_educador_id_organizacion_id_fkey"
      columns: ["educador_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "educadores"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshop_asignaciones_grupo_audiencia_id_organizacion_id_fkey"
      columns: ["grupo_audiencia_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "grupos_audiencia"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshop_asignaciones_lugar_id_organizacion_id_fkey"
      columns: ["lugar_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "lugares"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshop_asignaciones_workshop_id_organizacion_id_fkey"
      columns: ["workshop_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "workshops"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"workshop_conexion_participantes": {
                  Row: {
                    "apodo": string | null,"aprobado_en": string | null,"avatar": string,"conectado_desde": string | null,"dispositivo": string,"estado": Database["public"]['Enums']["estado_participante"],"id": number,"organizacion_id": number,"pidio_en": string,"segundos_conectado": number,"ultima_salida_en": string | null,"ultima_senal_en": string,"workshop_conexion_id": number
                  }
                  Insert: {
                    "apodo"?: string | null,"aprobado_en"?: string | null,"avatar": string,"conectado_desde"?: string | null,"dispositivo": string,"estado"?: Database["public"]['Enums']["estado_participante"],"id"?: never,"organizacion_id": number,"pidio_en"?: string,"segundos_conectado"?: number,"ultima_salida_en"?: string | null,"ultima_senal_en"?: string,"workshop_conexion_id": number
                  }
                  Update: {
                    "apodo"?: string | null,"aprobado_en"?: string | null,"avatar"?: string,"conectado_desde"?: string | null,"dispositivo"?: string,"estado"?: Database["public"]['Enums']["estado_participante"],"id"?: never,"organizacion_id"?: number,"pidio_en"?: string,"segundos_conectado"?: number,"ultima_salida_en"?: string | null,"ultima_senal_en"?: string,"workshop_conexion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_conexion_participant_workshop_conexion_id_organiz_fkey"
      columns: ["workshop_conexion_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "workshop_conexiones"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"workshop_conexiones": {
                  Row: {
                    "abierta_en": string,"cerrada_en": string | null,"codigo": string,"id": number,"llave_hash": string,"organizacion_id": number,"workshop_asignacion_id": number
                  }
                  Insert: {
                    "abierta_en"?: string,"cerrada_en"?: string | null,"codigo": string,"id"?: never,"llave_hash": string,"organizacion_id": number,"workshop_asignacion_id": number
                  }
                  Update: {
                    "abierta_en"?: string,"cerrada_en"?: string | null,"codigo"?: string,"id"?: never,"llave_hash"?: string,"organizacion_id"?: number,"workshop_asignacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_conexiones_workshop_asignacion_id_organizacion_id_fkey"
      columns: ["workshop_asignacion_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "workshop_asignaciones"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"workshop_educador_grupos": {
                  Row: {
                    "educador_grupo_id": number,"organizacion_id": number,"workshop_id": number
                  }
                  Insert: {
                    "educador_grupo_id": number,"organizacion_id": number,"workshop_id": number
                  }
                  Update: {
                    "educador_grupo_id"?: number,"organizacion_id"?: number,"workshop_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_educador_grupos_educador_grupo_id_organizacion_id_fkey"
      columns: ["educador_grupo_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "educador_grupos"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshop_educador_grupos_workshop_id_organizacion_id_fkey"
      columns: ["workshop_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "workshops"
      referencedColumns: ["id","organizacion_id"]
    }
                  ]
                },"workshop_feedback": {
                  Row: {
                    "asistentes_ninas": number | null,"asistentes_ninos": number | null,"asistentes_reales": number,"calificacion": number,"claridad_contenido": Database["public"]['Enums']["claridad_contenido"],"created_at": string,"dificultades_grupo": string | null,"id": number,"material_faltante": string | null,"participacion_grupo": Database["public"]['Enums']["participacion_grupo"],"updated_at": string,"workshop_asignacion_id": number
                  }
                  Insert: {
                    "asistentes_ninas"?: number | null,"asistentes_ninos"?: number | null,"asistentes_reales": number,"calificacion": number,"claridad_contenido": Database["public"]['Enums']["claridad_contenido"],"created_at"?: string,"dificultades_grupo"?: string | null,"id"?: never,"material_faltante"?: string | null,"participacion_grupo": Database["public"]['Enums']["participacion_grupo"],"updated_at"?: string,"workshop_asignacion_id": number
                  }
                  Update: {
                    "asistentes_ninas"?: number | null,"asistentes_ninos"?: number | null,"asistentes_reales"?: number,"calificacion"?: number,"claridad_contenido"?: Database["public"]['Enums']["claridad_contenido"],"created_at"?: string,"dificultades_grupo"?: string | null,"id"?: never,"material_faltante"?: string | null,"participacion_grupo"?: Database["public"]['Enums']["participacion_grupo"],"updated_at"?: string,"workshop_asignacion_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_feedback_workshop_asignacion_id_fkey"
      columns: ["workshop_asignacion_id"]
isOneToOne: true
      referencedRelation: "workshop_asignaciones"
      referencedColumns: ["id"]
    }
                  ]
                },"workshop_historial": {
                  Row: {
                    "created_at": string,"fecha_anterior": string | null,"fecha_nueva": string | null,"id": number,"motivo": string | null,"perfil_id": number | null,"tipo": Database["public"]['Enums']["tipo_cambio_workshop"],"workshop_asignacion_id": number | null,"workshop_id": number
                  }
                  Insert: {
                    "created_at"?: string,"fecha_anterior"?: string | null,"fecha_nueva"?: string | null,"id"?: never,"motivo"?: string | null,"perfil_id"?: number | null,"tipo": Database["public"]['Enums']["tipo_cambio_workshop"],"workshop_asignacion_id"?: number | null,"workshop_id": number
                  }
                  Update: {
                    "created_at"?: string,"fecha_anterior"?: string | null,"fecha_nueva"?: string | null,"id"?: never,"motivo"?: string | null,"perfil_id"?: number | null,"tipo"?: Database["public"]['Enums']["tipo_cambio_workshop"],"workshop_asignacion_id"?: number | null,"workshop_id"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshop_historial_perfil_id_fkey"
      columns: ["perfil_id"]
isOneToOne: false
      referencedRelation: "perfiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "workshop_historial_workshop_asignacion_id_fkey"
      columns: ["workshop_asignacion_id"]
isOneToOne: false
      referencedRelation: "workshop_asignaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "workshop_historial_workshop_id_fkey"
      columns: ["workshop_id"]
isOneToOne: false
      referencedRelation: "workshops"
      referencedColumns: ["id"]
    }
                  ]
                },"workshops": {
                  Row: {
                    "asistentes_estimados": number | null,"cancelado_en": string | null,"created_at": string,"espacio": string | null,"estado": Database["public"]['Enums']["estado_workshop"],"fecha_fin": string | null,"fecha_inicio": string | null,"finalizado_en": string | null,"grupo_audiencia_id": number | null,"hora_fin": string | null,"hora_inicio": string | null,"id": number,"idioma_contenido": Database["public"]['Enums']["idioma"],"jornada_id": number | null,"lugar_id": number | null,"modalidad": Database["public"]['Enums']["modalidad_workshop"],"motivo_cancelacion": string | null,"notas": string | null,"organizacion_id": number,"programa_id": number | null,"publicado_en": string | null,"reprogramaciones": number,"storyboard_id": number,"titulo": string | null
                  }
                  Insert: {
                    "asistentes_estimados"?: number | null,"cancelado_en"?: string | null,"created_at"?: string,"espacio"?: string | null,"estado"?: Database["public"]['Enums']["estado_workshop"],"fecha_fin"?: string | null,"fecha_inicio"?: string | null,"finalizado_en"?: string | null,"grupo_audiencia_id"?: number | null,"hora_fin"?: string | null,"hora_inicio"?: string | null,"id"?: never,"idioma_contenido"?: Database["public"]['Enums']["idioma"],"jornada_id"?: number | null,"lugar_id"?: number | null,"modalidad"?: Database["public"]['Enums']["modalidad_workshop"],"motivo_cancelacion"?: string | null,"notas"?: string | null,"organizacion_id": number,"programa_id"?: number | null,"publicado_en"?: string | null,"reprogramaciones"?: number,"storyboard_id": number,"titulo"?: string | null
                  }
                  Update: {
                    "asistentes_estimados"?: number | null,"cancelado_en"?: string | null,"created_at"?: string,"espacio"?: string | null,"estado"?: Database["public"]['Enums']["estado_workshop"],"fecha_fin"?: string | null,"fecha_inicio"?: string | null,"finalizado_en"?: string | null,"grupo_audiencia_id"?: number | null,"hora_fin"?: string | null,"hora_inicio"?: string | null,"id"?: never,"idioma_contenido"?: Database["public"]['Enums']["idioma"],"jornada_id"?: number | null,"lugar_id"?: number | null,"modalidad"?: Database["public"]['Enums']["modalidad_workshop"],"motivo_cancelacion"?: string | null,"notas"?: string | null,"organizacion_id"?: number,"programa_id"?: number | null,"publicado_en"?: string | null,"reprogramaciones"?: number,"storyboard_id"?: number,"titulo"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "workshops_grupo_audiencia_id_organizacion_id_fkey"
      columns: ["grupo_audiencia_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "grupos_audiencia"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshops_jornada_id_fkey"
      columns: ["jornada_id"]
isOneToOne: false
      referencedRelation: "jornadas"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "workshops_lugar_id_organizacion_id_fkey"
      columns: ["lugar_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "lugares"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshops_organizacion_id_fkey"
      columns: ["organizacion_id"]
isOneToOne: false
      referencedRelation: "organizaciones"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "workshops_programa_id_organizacion_id_fkey"
      columns: ["programa_id","organizacion_id"]
isOneToOne: false
      referencedRelation: "programas"
      referencedColumns: ["id","organizacion_id"]
    },{
      foreignKeyName: "workshops_storyboard_id_fkey"
      columns: ["storyboard_id"]
isOneToOne: false
      referencedRelation: "storyboards"
      referencedColumns: ["id"]
    }
                  ]
                }
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "asignacion_cierra_conexion":
{ Args: { "p_asignacion_id": number }; Returns: undefined
                           },
"clave_enlace_nuevo":
{ Args: { "p_correo": string }; Returns: Json
                           },
"conexion_aprobar":
{ Args: { "p_codigo": string,"p_dispositivos"?: (string)[],"p_llave": string }; Returns: Json
                           },
"conexion_codigo_nuevo":
{ Args: Record<PropertyKey, never>; Returns: string
                           },
"conexion_con_llave":
{ Args: { "p_codigo": string,"p_llave": string }; Returns: {
              "abierta_en": string,
"cerrada_en": string | null,
"codigo": string,
"id": number,
"llave_hash": string,
"organizacion_id": number,
"workshop_asignacion_id": number
            }
                          SetofOptions: {
        from: "*"
        to: "workshop_conexiones"
        isOneToOne: true
        isSetofReturn: false
      } },
"conexion_participantes":
{ Args: { "p_codigo": string,"p_llave": string }; Returns: Json
                           },
"conexion_presencia":
{ Args: { "p_codigo": string,"p_entran": (string)[],"p_llave": string,"p_salen": (string)[] }; Returns: undefined
                           },
"conexion_rechazar":
{ Args: { "p_codigo": string,"p_dispositivo": string,"p_llave": string }; Returns: boolean
                           },
"cuenta_sin_confirmar":
{ Args: { "p_correo": string }; Returns: string
                           },
"disponible_para_organizacion":
{ Args: { "p_organizacion_id": number,"p_storyboard_id": number }; Returns: boolean
                           },
"educador_acceso":
{ Args: { "p_token": string }; Returns: Json
                           },
"educador_aceptar_acceso":
{ Args: { "p_token": string }; Returns: Json
                           },
"educador_agendar":
{ Args: { "p_asignacion_id": number,"p_datos": Json }; Returns: undefined
                           },
"educador_agendar_otra":
{ Args: { "p_asignacion_id": number }; Returns: number
                           },
"educador_asignacion":
{ Args: { "p_asignacion_id": number,"p_ids": (number)[],"p_para": string }; Returns: {
              "asistentes_estimados": number | null,
"created_at": string,
"dispositivos_unidos": number | null,
"educador_id": number,
"espacio": string | null,
"estado": Database["public"]['Enums']["estado_asignacion"],
"fecha": string | null,
"grupo_audiencia_id": number | null,
"hora_fin": string | null,
"hora_inicio": string | null,
"id": number,
"iniciado_en": string | null,
"lugar_id": number | null,
"organizacion_id": number,
"terminado_en": string | null,
"workshop_id": number
            }
                          SetofOptions: {
        from: "*"
        to: "workshop_asignaciones"
        isOneToOne: true
        isSetofReturn: false
      } },
"educador_crear_acceso":
{ Args: { "p_educador_id": number }; Returns: Json
                           },
"educador_de_acceso":
{ Args: { "p_token": string }; Returns: {
              "acceso_correo_enviado_en": string | null,
"acceso_correo_error": string | null,
"acceso_creado_en": string | null,
"acceso_expira_en": string | null,
"acceso_token": string | null,
"activo": boolean,
"apellido": string | null,
"avatar": string | null,
"biografia": string | null,
"correo": string,
"created_at": string,
"deleted_at": string | null,
"id": number,
"idioma": Database["public"]['Enums']["idioma"],
"nombre": string,
"organizacion_id": number,
"pais": string | null,
"profesion": string | null,
"telefono": string | null,
"tiene_cuenta": boolean | null,
"usuario_id": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "educadores"
        isOneToOne: true
        isSetofReturn: false
      } },
"educador_eliminar":
{ Args: { "p_educador_id": number }; Returns: undefined
                           },
"educador_ficha":
{ Args: { "p_ids": (number)[] }; Returns: Json
                           },
"educador_guardar_feedback":
{ Args: { "p_asignacion_id": number,"p_feedback": Json }; Returns: Json
                           },
"educador_guia":
{ Args: { "p_asignacion_id": number }; Returns: Json
                           },
"educador_iniciar":
{ Args: { "p_asignacion_id": number }; Returns: Json
                           },
"educador_lugares_y_audiencias":
{ Args: { "p_asignacion_id": number }; Returns: Json
                           },
"educador_quitar_asignacion":
{ Args: { "p_asignacion_id": number }; Returns: undefined
                           },
"educador_revocar_acceso":
{ Args: { "p_educador_id": number }; Returns: undefined
                           },
"educador_sesion":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"educador_terminar":
{ Args: { "p_asignacion_id": number }; Returns: undefined
                           },
"educador_tiene_historial":
{ Args: { "p_educador_id": number }; Returns: boolean
                           },
"educador_vincular":
{ Args: { "p_educador": Database["public"]['Tables']["educadores"]['Row'],"p_usuario_id": string }; Returns: Json
                           },
"educador_vincular_acceso":
{ Args: { "p_token": string,"p_usuario_id": string }; Returns: Json
                           },
"educador_workshops":
{ Args: { "p_desde"?: string,"p_hasta"?: string }; Returns: Json
                           },
"educadores_de_sesion":
{ Args: Record<PropertyKey, never>; Returns: (number)[]
                           },
"enlace_puede_salir":
{ Args: { "p_correo": string }; Returns: boolean
                           },
"es_superadmin":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"etiquetas_de_categoria":
{ Args: { "p_categoria": Database["public"]['Enums']["categoria_storyboard"],"p_etiquetas": (Database["public"]['Enums']["etiqueta_storyboard"])[] }; Returns: boolean
                           },
"finalizar_workshops_vencidos":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"guardar_unidad_estudio":
{ Args: { "p_unidad": Json }; Returns: number
                           },
"hogar_catalogo":
{ Args: { "p_pais": string }; Returns: Json
                           },
"hogar_eliminar_cuenta":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"hogar_enlace_nuevo":
{ Args: { "p_correo": string }; Returns: Json
                           },
"hogar_guardar_perfiles":
{ Args: { "p_perfiles": Json }; Returns: Json
                           },
"hogar_perfiles":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"localizado":
{ Args: { "p_idioma": Database["public"]['Enums']["idioma"],"p_respaldo"?: Database["public"]['Enums']["idioma"],"p_texto": Json }; Returns: string
                           },
"mi_perfil_id":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"mis_organizaciones":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"organizaciones_colaboro":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"organizaciones_opero":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"organizaciones_titular":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"organizaciones_visibles":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"paises_opero":
{ Args: Record<PropertyKey, never>; Returns: (string)[]
                           },
"participante_buscar":
{ Args: { "p_codigo": string }; Returns: Json
                           },
"participante_entrar":
{ Args: { "p_apodo"?: string,"p_avatar": string,"p_codigo": string,"p_dispositivo": string }; Returns: Json
                           },
"participante_estado":
{ Args: { "p_codigo": string,"p_dispositivo": string }; Returns: Json
                           },
"participante_retirar":
{ Args: { "p_codigo": string,"p_dispositivo": string }; Returns: boolean
                           },
"perfiles_editables":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"perfiles_visibles":
{ Args: Record<PropertyKey, never>; Returns: number[]
                           },
"platform_administradores":
{ Args: { "p_organizacion_id": number }; Returns: {
              "apellido": string,"created_at": string,"email": string,"id": number,"nombre": string,"perfil_id": number,"telefono_movil": string,"telefono_oficina": string,"titular": boolean,"ultimo_acceso": string
            }[]
                           },
"platform_eliminar_organizacion":
{ Args: { "p_organizacion_id": number }; Returns: undefined
                           },
"platform_uso":
{ Args: { "p_organizacion_id"?: number }; Returns: {
              "educadores": number,"educadores_sin_acceso": number,"jornadas": number,"organizacion_id": number,"personalizados": number,"talleres": number,"talleres_proximos": number,"ultima_actividad": string
            }[]
                           },
"publicar_storyboard":
{ Args: { "p_clave": string,"p_estado": Database["public"]['Enums']["estado_publicacion"],"p_organizacion"?: number,"p_paises": (string)[] }; Returns: undefined
                           },
"publicar_storyboard_hogar":
{ Args: { "p_clave": string,"p_hogar": boolean }; Returns: undefined
                           },
"reporte_talleres":
{ Args: { "p_comunidad_id"?: number,"p_desde": string,"p_grupo_audiencia_id"?: number,"p_hasta": string,"p_lugar_id"?: number,"p_organizacion_id": number,"p_programa_id"?: number }; Returns: Json
                           },
"sincronizar_storyboard":
{ Args: { "p_metadata": Json }; Returns: Json
                           },
"subcategoria_de_categoria":
{ Args: { "p_categoria": Database["public"]['Enums']["categoria_storyboard"],"p_subcategoria": Database["public"]['Enums']["subcategoria_storyboard"] }; Returns: boolean
                           },
"usuario_de_correo":
{ Args: { "p_correo": string }; Returns: string
                           },
"workshop_asigna_grupos":
{ Args: { "p_grupo_id"?: number,"p_workshop_id": number }; Returns: undefined
                           },
"workshop_empezado":
{ Args: { "p_workshop_id": number }; Returns: boolean
                           }
          }
          Enums: {
            "categoria_storyboard": "ALIMENTACION"|"ACTIVIDAD_FISICA"|"CUIDADO_PERSONAL"|"SALUD_EMOCIONAL","claridad_contenido": "POCO_CLARA"|"CLARA"|"MUY_CLARA","edicion_storyboard": "KIDS"|"PREADOLESCENTES"|"ADOLESCENTES","estado_asignacion": "PENDIENTE"|"EN_CURSO"|"COMPLETADO"|"CANCELADO","estado_invitacion": "PENDIENTE"|"USADA"|"EXPIRADA"|"REVOCADA"|"RECHAZADA","estado_licencia": "ACTIVA"|"VENCIDA"|"SUSPENDIDA"|"TRIAL","estado_participante": "ESPERANDO"|"APROBADO"|"RECHAZADO"|"QUITADO","estado_publicacion": "REGISTRADO"|"EN_REVISION"|"PUBLICADO"|"ARCHIVADO","estado_workshop": "BORRADOR"|"EN_REVISION"|"PUBLICADO"|"FINALIZADO"|"CANCELADO"|"ARCHIVADO","etiqueta_storyboard": "DIABETES"|"OBESIDAD"|"DESNUTRICION"|"ANEMIA"|"CELIAQUIA"|"ALERGIAS"|"HIPERTENSION"|"CARIES"|"SEDENTARISMO"|"ASMA"|"PIE_DIABETICO"|"INFECCIONES"|"AUTOESTIMA"|"NUTRICION"|"AVES","idioma": "es"|"en","modalidad_workshop": "PRESENCIAL"|"REMOTO"|"HIBRIDO","participacion_grupo": "BAJA"|"MEDIA"|"ALTA","rol_invitacion": "ADMIN"|"COLABORADOR","subcategoria_storyboard": "NUTRIENTES"|"HIDRATACION"|"CRECIMIENTO"|"ENERGIA"|"DIGESTION"|"PREVENCION"|"PROCESADOS"|"TEMPORADA"|"FUERZA"|"COORDINACION"|"HIGIENE"|"RUTINAS"|"PIEL"|"DESCANSO"|"ACEPTACION"|"CREENCIAS"|"MEDICINA"|"HABITOS"|"DESCUBRIMIENTO","tipo_cambio_workshop": "CANCELADO"|"REPROGRAMADO"|"FECHA_CAMBIADA"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "public": {
          Enums: {
            "categoria_storyboard": ["ALIMENTACION", "ACTIVIDAD_FISICA", "CUIDADO_PERSONAL", "SALUD_EMOCIONAL"],"claridad_contenido": ["POCO_CLARA", "CLARA", "MUY_CLARA"],"edicion_storyboard": ["KIDS", "PREADOLESCENTES", "ADOLESCENTES"],"estado_asignacion": ["PENDIENTE", "EN_CURSO", "COMPLETADO", "CANCELADO"],"estado_invitacion": ["PENDIENTE", "USADA", "EXPIRADA", "REVOCADA", "RECHAZADA"],"estado_licencia": ["ACTIVA", "VENCIDA", "SUSPENDIDA", "TRIAL"],"estado_participante": ["ESPERANDO", "APROBADO", "RECHAZADO", "QUITADO"],"estado_publicacion": ["REGISTRADO", "EN_REVISION", "PUBLICADO", "ARCHIVADO"],"estado_workshop": ["BORRADOR", "EN_REVISION", "PUBLICADO", "FINALIZADO", "CANCELADO", "ARCHIVADO"],"etiqueta_storyboard": ["DIABETES", "OBESIDAD", "DESNUTRICION", "ANEMIA", "CELIAQUIA", "ALERGIAS", "HIPERTENSION", "CARIES", "SEDENTARISMO", "ASMA", "PIE_DIABETICO", "INFECCIONES", "AUTOESTIMA", "NUTRICION", "AVES"],"idioma": ["es", "en"],"modalidad_workshop": ["PRESENCIAL", "REMOTO", "HIBRIDO"],"participacion_grupo": ["BAJA", "MEDIA", "ALTA"],"rol_invitacion": ["ADMIN", "COLABORADOR"],"subcategoria_storyboard": ["NUTRIENTES", "HIDRATACION", "CRECIMIENTO", "ENERGIA", "DIGESTION", "PREVENCION", "PROCESADOS", "TEMPORADA", "FUERZA", "COORDINACION", "HIGIENE", "RUTINAS", "PIEL", "DESCANSO", "ACEPTACION", "CREENCIAS", "MEDICINA", "HABITOS", "DESCUBRIMIENTO"],"tipo_cambio_workshop": ["CANCELADO", "REPROGRAMADO", "FECHA_CAMBIADA"]
          }
        }
} as const
