\getenv password NAMI_PASSWORD
CREATE ROLE nami LOGIN PASSWORD :'password';
GRANT CREATE ON SCHEMA public TO nami;
