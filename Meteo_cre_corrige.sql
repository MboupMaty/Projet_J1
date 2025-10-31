/*
////
-- =========================================================================== A
-- Meteo_cre.sql
-- ---------------------------------------------------------------------------
Activité : IFT187_2025-1
Encodage : UTF-8, sans BOM; fin de ligne Unix (LF)
Plateforme : PostgreSQL 9.4 à 17
Responsable : luc.lavoie@usherbrooke.ca
Version : 0.1.1a
Statut : base de développement
Résumé : Ajout des tables d’observations météorologiques..
-- =========================================================================== A
*/

/*
-- =========================================================================== B
////

Création du schéma correspondant à la collecte de données du sous-projet Meteo
du projet Herbivorie (voir [ddv]).

////
-- =========================================================================== B
*/

--
-- Spécification du schéma
--


SET SCHEMA 'Herbivorie';

CREATE DOMAIN Temperature
    -- Température plausible de l'air ambiant dans le sud du Québec (en Celsius)
  SMALLINT
  CHECK (VALUE BETWEEN -50 AND 50);

CREATE DOMAIN Humidite
    -- Taux d’humidité absolue de l'air ambiant (en pourcentage)
  SMALLINT
  CHECK (VALUE BETWEEN 0 AND 100);

CREATE DOMAIN HNP
    -- Hauteur normée de précipitations (en mm)
  SMALLINT
  CHECK (VALUE BETWEEN 0 AND 500);

CREATE DOMAIN Code_P
  CHAR(1)
  CHECK (VALUE BETWEEN 'A' AND 'Z');

CREATE DOMAIN Vitesse
  SMALLINT
  CHECK (VALUE BETWEEN 0 AND 300);

CREATE DOMAIN Pression
  SMALLINT
  CHECK (VALUE BETWEEN 900 AND 1100);

CREATE DOMAIN code_Unite
  CHAR(4)
    CHECK (VALUE IN ('°C', '%', 'km/h', 'hPa', 'mm'));

CREATE TABLE Unite
-- Création de la table Unité pour gérer les unités de mesures comme  la température, Pression etc...

(
    code_U code_Unite PRIMARY KEY,
    libelle_U TEXT NOT NULL
);

INSERT INTO Unite (code_U, libelle_U) VALUES
('°C', 'Degré Celsius'),
('%', 'Pourcentage d’humidité'),
('km/h', 'Kilomètre par heure'),
('hPa', 'Hectopascal (pression atmosphérique)'),
('mm', 'Millimètre de précipitation');

--CREATE TABLE JourMeteo
--(
  --  date Date_eco PRIMARY KEY,
    --note TEXT NOT NULL
--);

CREATE TABLE ObsTemperature
(
    -- Répertoire des observations de température.
    -- PRÉDICAT : Il a été observé en date du "date" que la variation de la température
    --            était comprise entre "temp_min" et "temp_max".
    --            À cette occasion, l’observateur a consigné le commentaire "note".
    date Date_eco NOT NULL,   
    temp_min Temperature NOT NULL,
    temp_max Temperature NOT NULL,
    note TEXT NULL,
    code_U code_Unite NOT NULL,
    CONSTRAINT ObsTemperature_pk PRIMARY KEY (date),
    CONSTRAINT ObsTemperature_fk1 FOREIGN KEY (code_U) REFERENCES Unite(code_U)
    ON DELETE CASCADE
);

CREATE TABLE ObsHumidite

(
    -- Répertoire des observations de taux d'humidité.
    -- PRÉDICAT : Il a été observé en date du "date" que la variation de l'humidité absolue
    --            était comprise entre "hum_min" et "hum_max".
    date Date_eco NOT NULL,
    hum_min Humidite NOT NULL,
    hum_max Humidite NOT NULL,
    code_U code_Unite NOT NULL,
    CONSTRAINT ObsHumidite_pk PRIMARY KEY (date),
    CONSTRAINT ObsHumidite_fk1 FOREIGN KEY (code_U) REFERENCES Unite(code_U)
    ON DELETE CASCADE

  
);

CREATE TABLE ObsVents
(
    -- Répertoire des observations de vitesse des vents.
    -- PRÉDICAT : Il a été observé en date du "date" que la variation de la vitesse des vents
    --            était comprise entre "vent_min" et "vent_max".
    date Date_eco NOT NULL,
    vent_min Vitesse NOT NULL,
    vent_max Vitesse NOT NULL,
    code_U code_Unite NOT NULL,
    CONSTRAINT ObsVents_pk PRIMARY KEY (date),
    CONSTRAINT ObsVents_fk1 FOREIGN KEY (code_U) REFERENCES Unite(code_U)
    ON DELETE CASCADE
);

CREATE TABLE ObsPression
(
    -- Répertoire des observations de vitesse de pression atmosphérique.
    -- PRÉDICAT : Il a été observé en date du "date" que la variation de la pression atmosphérique
    --            était comprise entre "vent_min" et "vent_max".
    date Date_eco NOT NULL,
    pres_min Pression NOT NULL,
    pres_max Pression NOT NULL,
    code_U code_Unite NOT NULL,
    CONSTRAINT ObsPression_pk PRIMARY KEY (date),
    CONSTRAINT ObsPression_fk1 FOREIGN KEY (code_U) REFERENCES Unite(code_U)
    ON DELETE CASCADE
);

CREATE TABLE TypePrecipitations
(
    code Code_P NOT NULL PRIMARY KEY,
    libelle TEXT NOT NULL
);

INSERT INTO TypePrecipitations (code, libelle) VALUES 
('G', 'Grêle'),
('N', 'Neige'),
('P', 'Pluie');

CREATE TABLE ObsPrecipitations
(
    date Date_eco NOT NULL,
    prec_tot HNP NOT NULL,
    code Code_P NOT NULL,
    code_U code_Unite NOT NULL,
    CONSTRAINT ObsPrecipitations_pk PRIMARY KEY (date),
    CONSTRAINT ObsPrecipitations_fk2 FOREIGN KEY (code_U) REFERENCES Unite(code_U)
        ON DELETE CASCADE,
    CONSTRAINT ObsPrecipitations_fk1 FOREIGN KEY (code) REFERENCES TypePrecipitations(code)
      ON DELETE CASCADE
);


-- Gestion des valeurs manquantes : On a utilisé l'approche de McGovern (en representant les manques par des absences de tuples dans les tables d'observations).



-- ##################
-- Y2 : Table CarnetMeteo
-- ##################
CREATE TABLE CarnetMeteo
  -- Carnet de terrain contenant les données brutes des observations météorologiques.
  -- La table est utilisée afin de vérifier les données en vue de leur insertion
  -- dans le modèle de données.
(
  temp_min  text,   -- la température minimale,
  temp_max  text,   -- la température maximale,
  hum_min   text,   -- le taux d’humidité absolue minimal (en pourcentage),
  hum_max   text,   -- le taux d’humidité absolue maximal (en pourcentage),
  prec_tot  text,   -- les précipitations totales (en mm),
  prec_nat  text,   -- la nature des précipitations (un texte codifié, voir Code_P et TypePrecipitations),
  vent_min  text,   -- la vitesse minimale des vents (en km/h),
  vent_max  text,   -- la vitesse maximale des vents (en km/h),
  pres_min  text,   -- la pression atmosphérique minimale (en hPa),
  pres_max  text,   -- la pression atmosphérique maximale (en hPa),
  date      text,   -- date de la prise de données
  -- JJ     text,   -- jour julien de la prise de données ; inutilisé dans le présent contexte
  note      text    -- note supplémentaire à propos des conditions du jour
);

