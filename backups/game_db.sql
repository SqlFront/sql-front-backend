--
-- PostgreSQL database dump
--

-- Dumped from database version 15.13
-- Dumped by pg_dump version 15.13

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: battle; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle (
    id bigint NOT NULL,
    battle_name character varying NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    location character varying NOT NULL,
    result character varying NOT NULL,
    importance_level character varying,
    outcome character varying(32) DEFAULT 'победа СССР'::character varying NOT NULL,
    CONSTRAINT battle_importance_level_check CHECK (((importance_level)::text = ANY (ARRAY[('стратегическая'::character varying)::text, ('фронтовая'::character varying)::text, ('тактическая'::character varying)::text]))),
    CONSTRAINT battle_outcome_check CHECK (((outcome)::text = ANY ((ARRAY['победа СССР'::character varying, 'поражение СССР'::character varying, 'тактическая ничья'::character varying])::text[])))
);


ALTER TABLE public.battle OWNER TO postgres;

--
-- Name: COLUMN battle.outcome; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.battle.outcome IS 'Исход сражения: победа СССР, поражение СССР, тактическая ничья';


--
-- Name: battle_enemy_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle_enemy_unit (
    battle_id bigint NOT NULL,
    enemy_unit_id bigint NOT NULL
);


ALTER TABLE public.battle_enemy_unit OWNER TO postgres;

--
-- Name: COLUMN battle_enemy_unit.battle_id; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.battle_enemy_unit.battle_id IS 'Связь между боями и участвовавшими немецкими частями';


--
-- Name: battle_military_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle_military_unit (
    battle_id bigint NOT NULL,
    unit_id bigint NOT NULL
);


ALTER TABLE public.battle_military_unit OWNER TO postgres;

--
-- Name: TABLE battle_military_unit; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.battle_military_unit IS 'Связь между сражениями и участвовавшими советскими частями';


--
-- Name: enemy_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.enemy_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying NOT NULL,
    commander character varying NOT NULL,
    location character varying NOT NULL,
    formation_date date NOT NULL,
    destruction_date date,
    CONSTRAINT enemy_unit_unit_type_check CHECK (((unit_type)::text = ANY (ARRAY[('танковая'::character varying)::text, ('пехотная'::character varying)::text, ('авиационная'::character varying)::text, ('СС'::character varying)::text, ('артиллерийская'::character varying)::text, ('резервная'::character varying)::text])))
);


ALTER TABLE public.enemy_unit OWNER TO postgres;

--
-- Name: TABLE enemy_unit; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.enemy_unit IS 'Подразделения вермахта и СС с историческими данными';


--
-- Name: COLUMN enemy_unit.unit_type; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.unit_type IS 'Тип подразделения: танковая, пехотная, авиационная, СС и др.';


--
-- Name: COLUMN enemy_unit.commander; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.commander IS 'Командир части на момент наибольшей активности';


--
-- Name: COLUMN enemy_unit.destruction_date; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.destruction_date IS 'Дата разгрома/ликвидации или капитуляции соединения (NULL — не было разгромлено в боях на советско-германском фронте)';


--
-- Name: equipment; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment (
    id bigint NOT NULL,
    unit_id bigint,
    equipment_type character varying NOT NULL,
    item_name character varying NOT NULL,
    quantity integer NOT NULL,
    last_replenishment date NOT NULL
);


ALTER TABLE public.equipment OWNER TO postgres;

--
-- Name: equipment_assignment; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment_assignment (
    id bigint NOT NULL,
    soldier_id bigint,
    equipment_id bigint,
    issue_date date NOT NULL,
    quantity integer NOT NULL
);


ALTER TABLE public.equipment_assignment OWNER TO postgres;

--
-- Name: equipment_audit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment_audit (
    id integer NOT NULL,
    item_name character varying NOT NULL,
    added_at date DEFAULT CURRENT_DATE
);


ALTER TABLE public.equipment_audit OWNER TO postgres;

--
-- Name: equipment_audit_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.equipment_audit_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.equipment_audit_id_seq OWNER TO postgres;

--
-- Name: equipment_audit_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.equipment_audit_id_seq OWNED BY public.equipment_audit.id;


--
-- Name: medal; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.medal (
    id bigint NOT NULL,
    medal_name character varying NOT NULL,
    establishment_date date NOT NULL,
    award_criteria text
);


ALTER TABLE public.medal OWNER TO postgres;

--
-- Name: military_service; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.military_service (
    id bigint NOT NULL,
    soldier_id bigint,
    unit_id bigint,
    start_date date NOT NULL,
    end_date date
);


ALTER TABLE public.military_service OWNER TO postgres;

--
-- Name: military_service_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.military_service_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.military_service_id_seq OWNER TO postgres;

--
-- Name: military_service_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.military_service_id_seq OWNED BY public.military_service.id;


--
-- Name: military_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.military_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying NOT NULL,
    location character varying NOT NULL,
    formation_date date NOT NULL,
    combat_efficiency numeric
);


ALTER TABLE public.military_unit OWNER TO postgres;

--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.schema_migrations (
    id integer NOT NULL,
    version character varying(255) NOT NULL,
    applied_at timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.schema_migrations OWNER TO postgres;

--
-- Name: schema_migrations_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.schema_migrations_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.schema_migrations_id_seq OWNER TO postgres;

--
-- Name: schema_migrations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.schema_migrations_id_seq OWNED BY public.schema_migrations.id;


--
-- Name: soldier; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.soldier (
    id bigint NOT NULL,
    full_name character varying NOT NULL,
    birth_year integer NOT NULL,
    gender character varying,
    rank character varying NOT NULL,
    branch character varying NOT NULL,
    enlistment_city character varying NOT NULL,
    status character varying,
    enlistment_date date NOT NULL,
    specialty character varying,
    CONSTRAINT soldier_gender_check CHECK (((gender)::text = ANY (ARRAY[('мужской'::character varying)::text, ('женский'::character varying)::text]))),
    CONSTRAINT soldier_status_check CHECK (((status)::text = ANY (ARRAY[('жив'::character varying)::text, ('убит'::character varying)::text, ('пропал без вести'::character varying)::text, ('ранен'::character varying)::text])))
);


ALTER TABLE public.soldier OWNER TO postgres;

--
-- Name: COLUMN soldier.specialty; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.soldier.specialty IS 'Воинская специальность или должность';


--
-- Name: soldier_medal; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.soldier_medal (
    soldier_id bigint NOT NULL,
    medal_id bigint NOT NULL,
    award_date date NOT NULL
);


ALTER TABLE public.soldier_medal OWNER TO postgres;

--
-- Name: equipment_audit id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_audit ALTER COLUMN id SET DEFAULT nextval('public.equipment_audit_id_seq'::regclass);


--
-- Name: military_service id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service ALTER COLUMN id SET DEFAULT nextval('public.military_service_id_seq'::regclass);


--
-- Name: schema_migrations id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations ALTER COLUMN id SET DEFAULT nextval('public.schema_migrations_id_seq'::regclass);


--
-- Data for Name: battle; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle VALUES (1, 'Оборона Брестской крепости', '1941-06-22', '1941-06-29', 'Брест', 'сдерживание противника', 'стратегическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (2, 'Битва за Москву', '1941-09-30', '1942-04-20', 'Москва', 'победа СССР', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (3, 'Сталинградская битва', '1942-07-17', '1943-02-02', 'Сталинград', 'окружение армии Паулюса', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (4, 'Курская битва', '1943-07-05', '1943-08-23', 'Курск', 'разгром немецких танковых сил', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (5, 'Операция "Багратион"', '1944-06-23', '1944-08-29', 'Белоруссия', 'освобождение Белоруссии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (6, 'Блокада Ленинграда', '1941-09-08', '1944-01-27', 'Ленинград', 'прорыв блокады', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (7, 'Оборона Севастополя', '1941-10-30', '1942-07-04', 'Севастополь', 'временная потеря города', 'тактическая', 'поражение СССР');
INSERT INTO public.battle VALUES (8, 'Битва за Берлин', '1945-04-16', '1945-05-08', 'Берлин', 'взятие столицы Рейха', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (9, 'Висло-Одерская операция', '1945-01-12', '1945-02-03', 'Польша', 'освобождение Польши', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (10, 'Будапештская операция', '1944-10-29', '1945-02-13', 'Венгрия', 'капитуляция гарнизона', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (11, 'Ржевская битва', '1942-01-08', '1943-03-31', 'Ржев', 'тактическая победа вермахта', 'фронтовая', 'поражение СССР');
INSERT INTO public.battle VALUES (12, 'Оборона Заполярья', '1941-06-29', '1944-10-01', 'Мурманск', 'срыв плана "Серебряная лисица"', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (13, 'Харьковская операция', '1942-05-12', '1942-05-28', 'Харьков', 'окружение советских войск', 'фронтовая', 'поражение СССР');
INSERT INTO public.battle VALUES (14, 'Смоленское сражение', '1941-07-10', '1941-09-10', 'Смоленск', 'задержка наступления на Москву', 'стратегическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (15, 'Битва за Днепр', '1943-08-26', '1943-12-23', 'Днепр', 'освобождение Киева', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (17, 'Таллинский переход', '1941-08-27', '1941-08-30', 'Балтийское море', 'эвакуация флота', 'тактическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (18, 'Демянская операция', '1942-02-20', '1942-05-20', 'Новгородская обл.', 'окружение демянской группировки', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (19, 'Прорыв блокады Ленинграда', '1943-01-12', '1943-01-30', 'Ленинград', 'операция "Искра"', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (20, 'Корсунь-Шевченковская операция', '1944-01-24', '1944-02-17', 'Украина', 'разгром группировки вермахта', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (21, 'Битва за Воронеж', '1942-06-28', '1943-01-25', 'Воронеж', 'освобождение города', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (22, 'Керченско-Эльтигенская операция', '1943-10-31', '1943-12-11', 'Керчь', 'плацдарм для Крыма', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (23, 'Балатонская операция', '1945-03-06', '1945-03-15', 'Венгрия', 'отражение контрудара', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (24, 'Восточно-Прусская операция', '1945-01-13', '1945-04-25', 'Кёнигсберг', 'ликвидация группировки', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (25, 'Маньчжурская операция', '1945-08-09', '1945-09-02', 'Маньчжурия', 'разгром Квантунской армии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (26, 'Битва за Кавказ', '1942-07-25', '1943-10-09', 'Кавказ', 'освобождение нефтяных районов', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (27, 'Оборона Тулы', '1941-10-24', '1941-12-05', 'Тула', 'срыв плана окружения Москвы', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (29, 'Пражская операция', '1945-05-06', '1945-05-11', 'Прага', 'освобождение Чехословакии', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (30, 'Битва при Дебрецене', '1944-10-06', '1944-10-29', 'Венгрия', 'прорыв к Будапешту', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (31, 'Операция "Уран"', '1942-11-19', '1943-02-02', 'Сталинград', 'окружение 6-й армии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (32, 'Освобождение Киева', '1943-11-03', '1943-11-13', 'Киев', 'освобождение столицы УССР', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (33, 'Освобождение Минска', '1944-06-29', '1944-07-04', 'Минск', 'освобождение столицы БССР', 'стратегическая', 'победа СССР');


--
-- Data for Name: battle_enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_enemy_unit VALUES (3, 1);
INSERT INTO public.battle_enemy_unit VALUES (4, 2);
INSERT INTO public.battle_enemy_unit VALUES (14, 5);
INSERT INTO public.battle_enemy_unit VALUES (8, 3);
INSERT INTO public.battle_enemy_unit VALUES (11, 9);
INSERT INTO public.battle_enemy_unit VALUES (20, 10);
INSERT INTO public.battle_enemy_unit VALUES (12, 11);
INSERT INTO public.battle_enemy_unit VALUES (18, 13);
INSERT INTO public.battle_enemy_unit VALUES (14, 14);
INSERT INTO public.battle_enemy_unit VALUES (3, 17);
INSERT INTO public.battle_enemy_unit VALUES (4, 18);
INSERT INTO public.battle_enemy_unit VALUES (3, 19);
INSERT INTO public.battle_enemy_unit VALUES (6, 20);
INSERT INTO public.battle_enemy_unit VALUES (7, 21);
INSERT INTO public.battle_enemy_unit VALUES (4, 22);
INSERT INTO public.battle_enemy_unit VALUES (3, 23);
INSERT INTO public.battle_enemy_unit VALUES (2, 24);
INSERT INTO public.battle_enemy_unit VALUES (26, 25);
INSERT INTO public.battle_enemy_unit VALUES (14, 26);
INSERT INTO public.battle_enemy_unit VALUES (18, 27);
INSERT INTO public.battle_enemy_unit VALUES (7, 28);
INSERT INTO public.battle_enemy_unit VALUES (26, 29);
INSERT INTO public.battle_enemy_unit VALUES (4, 30);
INSERT INTO public.battle_enemy_unit VALUES (5, 32);
INSERT INTO public.battle_enemy_unit VALUES (18, 33);
INSERT INTO public.battle_enemy_unit VALUES (4, 35);
INSERT INTO public.battle_enemy_unit VALUES (5, 36);
INSERT INTO public.battle_enemy_unit VALUES (30, 37);
INSERT INTO public.battle_enemy_unit VALUES (12, 38);
INSERT INTO public.battle_enemy_unit VALUES (20, 39);
INSERT INTO public.battle_enemy_unit VALUES (7, 40);
INSERT INTO public.battle_enemy_unit VALUES (3, 51);
INSERT INTO public.battle_enemy_unit VALUES (4, 47);
INSERT INTO public.battle_enemy_unit VALUES (18, 53);
INSERT INTO public.battle_enemy_unit VALUES (24, 54);
INSERT INTO public.battle_enemy_unit VALUES (4, 55);
INSERT INTO public.battle_enemy_unit VALUES (7, 56);
INSERT INTO public.battle_enemy_unit VALUES (20, 57);
INSERT INTO public.battle_enemy_unit VALUES (3, 58);
INSERT INTO public.battle_enemy_unit VALUES (26, 59);
INSERT INTO public.battle_enemy_unit VALUES (4, 60);
INSERT INTO public.battle_enemy_unit VALUES (6, 50);
INSERT INTO public.battle_enemy_unit VALUES (2, 42);
INSERT INTO public.battle_enemy_unit VALUES (3, 43);
INSERT INTO public.battle_enemy_unit VALUES (11, 44);
INSERT INTO public.battle_enemy_unit VALUES (6, 45);
INSERT INTO public.battle_enemy_unit VALUES (5, 46);
INSERT INTO public.battle_enemy_unit VALUES (5, 49);
INSERT INTO public.battle_enemy_unit VALUES (26, 41);
INSERT INTO public.battle_enemy_unit VALUES (10, 61);
INSERT INTO public.battle_enemy_unit VALUES (1, 16);
INSERT INTO public.battle_enemy_unit VALUES (24, 8);
INSERT INTO public.battle_enemy_unit VALUES (4, 8);
INSERT INTO public.battle_enemy_unit VALUES (25, 62);
INSERT INTO public.battle_enemy_unit VALUES (31, 1);
INSERT INTO public.battle_enemy_unit VALUES (31, 19);
INSERT INTO public.battle_enemy_unit VALUES (32, 26);
INSERT INTO public.battle_enemy_unit VALUES (33, 6);
INSERT INTO public.battle_enemy_unit VALUES (33, 9);
INSERT INTO public.battle_enemy_unit VALUES (13, 9);
INSERT INTO public.battle_enemy_unit VALUES (13, 17);


--
-- Data for Name: battle_military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_military_unit VALUES (1, 15);
INSERT INTO public.battle_military_unit VALUES (2, 1);
INSERT INTO public.battle_military_unit VALUES (2, 6);
INSERT INTO public.battle_military_unit VALUES (3, 2);
INSERT INTO public.battle_military_unit VALUES (3, 13);
INSERT INTO public.battle_military_unit VALUES (3, 18);
INSERT INTO public.battle_military_unit VALUES (3, 26);
INSERT INTO public.battle_military_unit VALUES (4, 5);
INSERT INTO public.battle_military_unit VALUES (4, 20);
INSERT INTO public.battle_military_unit VALUES (4, 23);
INSERT INTO public.battle_military_unit VALUES (4, 29);
INSERT INTO public.battle_military_unit VALUES (5, 3);
INSERT INTO public.battle_military_unit VALUES (5, 8);
INSERT INTO public.battle_military_unit VALUES (5, 9);
INSERT INTO public.battle_military_unit VALUES (6, 14);
INSERT INTO public.battle_military_unit VALUES (6, 19);
INSERT INTO public.battle_military_unit VALUES (6, 30);
INSERT INTO public.battle_military_unit VALUES (7, 12);
INSERT INTO public.battle_military_unit VALUES (8, 4);
INSERT INTO public.battle_military_unit VALUES (8, 8);
INSERT INTO public.battle_military_unit VALUES (9, 3);
INSERT INTO public.battle_military_unit VALUES (9, 4);
INSERT INTO public.battle_military_unit VALUES (10, 28);
INSERT INTO public.battle_military_unit VALUES (11, 1);
INSERT INTO public.battle_military_unit VALUES (11, 11);
INSERT INTO public.battle_military_unit VALUES (11, 15);
INSERT INTO public.battle_military_unit VALUES (12, 14);
INSERT INTO public.battle_military_unit VALUES (13, 17);
INSERT INTO public.battle_military_unit VALUES (14, 1);
INSERT INTO public.battle_military_unit VALUES (14, 19);
INSERT INTO public.battle_military_unit VALUES (15, 2);
INSERT INTO public.battle_military_unit VALUES (15, 21);
INSERT INTO public.battle_military_unit VALUES (17, 15);
INSERT INTO public.battle_military_unit VALUES (18, 7);
INSERT INTO public.battle_military_unit VALUES (18, 14);
INSERT INTO public.battle_military_unit VALUES (19, 7);
INSERT INTO public.battle_military_unit VALUES (20, 3);
INSERT INTO public.battle_military_unit VALUES (20, 17);
INSERT INTO public.battle_military_unit VALUES (21, 2);
INSERT INTO public.battle_military_unit VALUES (22, 16);
INSERT INTO public.battle_military_unit VALUES (23, 8);
INSERT INTO public.battle_military_unit VALUES (23, 28);
INSERT INTO public.battle_military_unit VALUES (24, 9);
INSERT INTO public.battle_military_unit VALUES (24, 10);
INSERT INTO public.battle_military_unit VALUES (25, 25);
INSERT INTO public.battle_military_unit VALUES (26, 28);
INSERT INTO public.battle_military_unit VALUES (27, 22);
INSERT INTO public.battle_military_unit VALUES (29, 3);
INSERT INTO public.battle_military_unit VALUES (30, 28);
INSERT INTO public.battle_military_unit VALUES (4, 3);
INSERT INTO public.battle_military_unit VALUES (18, 17);
INSERT INTO public.battle_military_unit VALUES (29, 17);
INSERT INTO public.battle_military_unit VALUES (3, 21);
INSERT INTO public.battle_military_unit VALUES (31, 2);
INSERT INTO public.battle_military_unit VALUES (31, 21);
INSERT INTO public.battle_military_unit VALUES (31, 26);
INSERT INTO public.battle_military_unit VALUES (32, 3);
INSERT INTO public.battle_military_unit VALUES (32, 21);
INSERT INTO public.battle_military_unit VALUES (33, 8);
INSERT INTO public.battle_military_unit VALUES (33, 9);


--
-- Data for Name: enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.enemy_unit VALUES (1, '6-я армия', 'пехотная', 'Фридрих Паулюс', 'Сталинград', '1939-10-10', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (3, '1-я танковая дивизия СС "Лейбштандарт Адольф Гитлер"', 'СС', 'Теодор Виш', 'Харьков', '1933-11-09', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (5, '56-й танковый корпус', 'танковая', 'Фердинанд Шааль', 'Ржев', '1941-02-01', '1944-06-22');
INSERT INTO public.enemy_unit VALUES (6, 'Группа армий "Центр"', 'пехотная', 'Гюнтер фон Клюге', 'Смоленск', '1941-06-22', '1945-04-28');
INSERT INTO public.enemy_unit VALUES (7, '502-й тяжёлый танковый батальон', 'танковая', 'Отто Кариус', 'Нарва', '1942-05-01', '1945-05-01');
INSERT INTO public.enemy_unit VALUES (8, 'Дивизия "Великая Германия"', 'пехотная', 'Вальтер Хёрнлайн', 'Курск', '1942-04-12', '1945-04-25');
INSERT INTO public.enemy_unit VALUES (9, '9-я армия', 'пехотная', 'Вальтер Модель', 'Ржев', '1940-05-15', '1945-04-20');
INSERT INTO public.enemy_unit VALUES (10, '5-я танковая дивизия СС "Викинг"', 'СС', 'Герберт Отто Гилле', 'Украина', '1940-12-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (12, '78-я штурмовая дивизия', 'пехотная', 'Ганс Траут', 'Орёл', '1942-08-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (13, '502-й артиллерийский полк', 'артиллерийская', 'Фриц Штрахвиц', 'Демянск', '1941-06-22', '1944-02-28');
INSERT INTO public.enemy_unit VALUES (14, '3-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (15, 'Боевая группа "Пайпер"', 'танковая', 'Йоахим Пайпер', 'Арденны', '1944-12-10', '1945-01-22');
INSERT INTO public.enemy_unit VALUES (16, 'Бранденбург-800', 'СС', 'Теодор фон Хиппель', 'Восточный фронт', '1939-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (17, 'Дивизия "Мёртвая голова"', 'СС', 'Теодор Эйке', 'Харьков', '1939-11-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (18, '505-й тяжёлый танковый батальон', 'танковая', 'Эрнст Баркман', 'Курск', '1943-01-01', '1945-04-01');
INSERT INTO public.enemy_unit VALUES (19, '4-я танковая армия', 'танковая', 'Герман Гот', 'Сталинград', '1941-02-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (20, '16-я армия', 'пехотная', 'Эрнст Буш', 'Ленинград', '1939-10-01', '1944-06-22');
INSERT INTO public.enemy_unit VALUES (21, '11-я армия', 'пехотная', 'Эрих фон Манштейн', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (22, '503-й тяжёлый танковый батальон', 'танковая', 'Клеменс Хетцель', 'Курск', '1942-05-01', '1945-04-16');
INSERT INTO public.enemy_unit VALUES (23, 'Дивизия СС "Дас Райх"', 'СС', 'Вальтер Крюгер', 'Харьков', '1939-10-10', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (24, 'Эскадра JG3 "Удет"', 'авиационная', 'Вальтер Даль', 'Сталинград', '1939-05-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (25, '257-я пехотная дивизия', 'пехотная', 'Карл Шаландер', 'Кавказ', '1939-08-01', '1944-11-20');
INSERT INTO public.enemy_unit VALUES (26, 'Группа армий "Юг"', 'пехотная', 'Герд фон Рундштедт', 'Украина', '1941-06-22', '1944-09-01');
INSERT INTO public.enemy_unit VALUES (27, '17-я танковая дивизия', 'танковая', 'Ганс-Юрген фон Арним', 'Смоленск', '1940-11-01', '1944-08-01');
INSERT INTO public.enemy_unit VALUES (28, '22-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Мюллер', 'Крым', '1935-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (29, '1-я горнострелковая дивизия', 'пехотная', 'Хуберт Ланц', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (30, '505-й инженерный батальон', 'СС', 'Вальтер Шимана', 'Курск', '1942-03-01', '1943-08-20');
INSERT INTO public.enemy_unit VALUES (31, 'Боевая группа "Фельдхернхалле"', 'танковая', 'Ульрих Клеман', 'Будапешт', '1944-09-01', '1945-02-11');
INSERT INTO public.enemy_unit VALUES (32, 'Эскадра KG55 "Гриф"', 'авиационная', 'Эрих Хоффман', 'Орёл', '1939-09-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (33, '707-я пехотная дивизия', 'пехотная', 'Густав Хёне', 'Белоруссия', '1941-05-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (36, '201-я охранная дивизия', 'пехотная', 'Альфред Якоби', 'Белоруссия', '1941-06-22', '1944-07-01');
INSERT INTO public.enemy_unit VALUES (37, 'Боевая группа "Шульц"', 'СС', 'Отто Шульц', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (38, '5-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Карелия', '1940-11-01', '1944-09-19');
INSERT INTO public.enemy_unit VALUES (39, '8-я танковая дивизия', 'танковая', 'Вернер Фрибе', 'Украина', '1939-10-01', '1944-03-20');
INSERT INTO public.enemy_unit VALUES (40, 'Эскадра KG53 "Легион Кондор"', 'авиационная', 'Герберт Илефельд', 'Крым', '1939-09-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (41, '97-я егерская дивизия', 'пехотная', 'Эрих Рёпке', 'Кавказ', '1940-11-01', '1944-09-01');
INSERT INTO public.enemy_unit VALUES (42, '3-я танковая дивизия', 'танковая', 'Фридрих Кюн', 'Москва', '1935-10-01', '1943-03-20');
INSERT INTO public.enemy_unit VALUES (43, 'Эскадра KG76', 'авиационная', 'Вольфганг Швайкхард', 'Сталинград', '1939-09-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (44, '299-я пехотная дивизия', 'пехотная', 'Йозеф Харпе', 'Ржев', '1940-02-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (45, 'Дивизия СС "Нордланд"', 'СС', 'Фриц фон Шольц', 'Ленинград', '1943-03-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (46, '501-й тяжёлый танковый батальон', 'танковая', 'Эрих Лёве', 'Варшава', '1942-05-01', '1945-01-17');
INSERT INTO public.enemy_unit VALUES (47, '12-я танковая дивизия', 'танковая', 'Йозеф Харпе', 'Курск', '1940-10-01', '1944-08-20');
INSERT INTO public.enemy_unit VALUES (48, 'Эскадра JG51 "Мёльдерс"', 'авиационная', 'Вернер Мёльдерс', 'Смоленск', '1939-11-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (50, 'Группа армий "Север"', 'пехотная', 'Вильгельм фон Лееб', 'Ленинград', '1941-06-22', '1944-01-01');
INSERT INTO public.enemy_unit VALUES (51, '10-я танковая дивизия', 'танковая', 'Фердинанд Шааль', 'Сталинград', '1939-04-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (52, 'Эскадра KG4 "Генерал Вефер"', 'авиационная', 'Ганс-Йоахим Райнеке', 'Орёл', '1939-05-01', '1944-07-01');
INSERT INTO public.enemy_unit VALUES (53, '252-я пехотная дивизия', 'пехотная', 'Пауль Дрекман', 'Ржев', '1939-08-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (54, 'Боевая группа "Штайнер"', 'танковая', 'Феликс Штайнер', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (55, 'Эскадра KG27 "Бёльке"', 'авиационная', 'Генрих фон Риттер', 'Курск', '1939-09-01', '1944-04-01');
INSERT INTO public.enemy_unit VALUES (56, '131-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Хёнике', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (57, 'Дивизия СС "Флориан Гайер"', 'СС', 'Йоахим Райпе', 'Украина', '1943-06-01', '1945-04-20');
INSERT INTO public.enemy_unit VALUES (58, '23-я танковая дивизия', 'танковая', 'Ханс фон Бойнебург-Ленгсфельд', 'Сталинград', '1941-09-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (59, 'Эскадра JG77 "Герц Ас"', 'авиационная', 'Йоханнес Штейнхофф', 'Кубань', '1939-05-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (60, '337-я пехотная дивизия', 'пехотная', 'Карл Бек-Беренс', 'Курск', '1941-12-01', '1944-08-20');
INSERT INTO public.enemy_unit VALUES (61, '18-я дивизия СС "Хорст Вессель"', 'СС', 'Август-Вильгельм Трабандт', 'Венгрия', '1944-01-25', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (2, 'Армейская группа "Кемпф"', 'танковая', 'Вернер Кемпф', 'Курск', '1943-03-01', '1943-08-20');
INSERT INTO public.enemy_unit VALUES (35, 'Эскадра StG2 "Иммельман"', 'авиационная', 'Ханс-Ульрих Рудель', 'Курск', '1943-01-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (4, 'Люфтваффе: эскадра JG52', 'авиационная', 'Герман Граф', 'Кубань', '1941-06-22', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (11, 'Эскадра JG54 "Зелёное сердце"', 'авиационная', 'Ханс Траутлофт', 'Ленинград', '1939-02-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (49, '205-я пехотная дивизия', 'пехотная', 'Эрнст Хааке', 'Белоруссия', '1939-08-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (62, 'Квантунская армия', 'пехотная', 'Отодзо Ямада', 'Маньчжурия', '1919-04-12', '1945-09-02');
INSERT INTO public.enemy_unit VALUES (63, '19-я армия', 'резервная', 'Фридрих Визе', 'Франция', '1943-08-26', NULL);
INSERT INTO public.enemy_unit VALUES (64, '1-я парашютная армия', 'резервная', 'Курт Штудент', 'Нидерланды', '1944-09-04', NULL);


--
-- Data for Name: equipment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment VALUES (1, 1, 'оружие', 'Винтовка Мосина', 1200, '1942-03-01');
INSERT INTO public.equipment VALUES (3, 2, 'медицина', 'Аптечки полевые', 350, '1943-01-10');
INSERT INTO public.equipment VALUES (4, 2, 'артиллерия', '76-мм дивизионная пушка ЗИС-3', 24, '1942-11-10');
INSERT INTO public.equipment VALUES (5, 3, 'танки', 'Т-34', 58, '1943-07-05');
INSERT INTO public.equipment VALUES (7, 5, 'самолёты', 'Ил-2', 45, '1943-05-01');
INSERT INTO public.equipment VALUES (8, 6, 'реактивные снаряды', 'М-31', 1500, '1942-12-01');
INSERT INTO public.equipment VALUES (9, 7, 'инженерное', 'Сапёрная лопатка', 850, '1943-08-14');
INSERT INTO public.equipment VALUES (10, 8, 'танки', 'ИС-2', 42, '1944-10-01');
INSERT INTO public.equipment VALUES (11, 9, 'авиабомбы', 'ФАБ-100', 3200, '1943-09-05');
INSERT INTO public.equipment VALUES (12, 10, 'противотанковые', 'ПТРД', 68, '1944-02-28');
INSERT INTO public.equipment VALUES (13, 1, 'связь', 'Радиостанция РБМ', 15, '1942-05-10');
INSERT INTO public.equipment VALUES (14, 2, 'медицина', 'Плазменные флаконы', 480, '1943-12-01');
INSERT INTO public.equipment VALUES (20, 6, 'боеприпасы', 'Патроны 7.62 мм', 20000, '1942-12-01');
INSERT INTO public.equipment VALUES (6, 4, 'реактивная артиллерия', 'БМ-13 "Катюша"', 12, '1944-01-15');
INSERT INTO public.equipment VALUES (22, 12, 'миномёты', '82-мм батальонный миномёт БМ-37', 18, '1941-10-25');
INSERT INTO public.equipment VALUES (23, 12, 'миномёты', '50-мм ротный миномёт РМ-38', 24, '1942-04-12');
INSERT INTO public.equipment VALUES (2, 1, 'боеприпасы', 'Патроны 7.62 мм', 35000, '1941-11-18');
INSERT INTO public.equipment VALUES (15, 2, 'боеприпасы', 'Патроны 7.62 мм', 80000, '1942-07-22');
INSERT INTO public.equipment VALUES (16, 13, 'боеприпасы', 'Патроны 7.62 мм', 2500, '1942-09-14');
INSERT INTO public.equipment VALUES (17, 18, 'боеприпасы', 'Патроны 7.62 мм', 6000, '1942-06-18');
INSERT INTO public.equipment VALUES (18, 21, 'боеприпасы', 'Патроны 7.62 мм', 12000, '1942-10-08');
INSERT INTO public.equipment VALUES (19, 26, 'боеприпасы', 'Патроны 7.62 мм', 28000, '1942-08-25');
INSERT INTO public.equipment VALUES (21, 13, 'медицина', 'Аптечки полевые', 180, '1942-09-20');
INSERT INTO public.equipment VALUES (24, 12, 'медицина', 'Аптечки полевые', 220, '1941-12-03');
INSERT INTO public.equipment VALUES (25, 4, 'оружие', 'Снайперская винтовка СВТ-40', 85, '1943-04-05');
INSERT INTO public.equipment VALUES (26, 8, 'связь', 'Радиостанция РБМ-5', 22, '1943-05-18');
INSERT INTO public.equipment VALUES (27, 9, 'оружие', 'Пистолет-пулемёт ППШ-41', 140, '1943-01-10');
INSERT INTO public.equipment VALUES (28, 3, 'связь', 'Танковая радиостанция 9-Р', 45, '1943-02-12');
INSERT INTO public.equipment VALUES (29, 5, 'медицина', 'Аптечки бортовые', 190, '1942-09-12');
INSERT INTO public.equipment VALUES (30, 23, 'инженерное', 'Миноискатель ВИМ-203', 64, '1943-06-02');
INSERT INTO public.equipment VALUES (31, 29, 'боеприпасы', 'Патроны 7.62 мм', 18000, '1943-05-14');
INSERT INTO public.equipment VALUES (32, 3, 'боеприпасы', 'Снаряды 76 мм', 4200, '1943-07-01');
INSERT INTO public.equipment VALUES (33, 20, 'медицина', 'Индивидуальный пакет ППИ-1', 310, '1943-06-15');
INSERT INTO public.equipment VALUES (34, 26, 'артиллерия', '45-мм противотанковая пушка', 16, '1942-07-18');
INSERT INTO public.equipment VALUES (35, 1, 'артиллерия', '122-мм гаубица М-30', 12, '1941-09-12');
INSERT INTO public.equipment VALUES (36, 1, 'боеприпасы', 'Патроны 7.62 мм (доп.)', 42000, '1942-05-28');
INSERT INTO public.equipment VALUES (37, 2, 'боеприпасы', 'Снаряды 76 мм', 15000, '1942-10-14');
INSERT INTO public.equipment VALUES (38, 12, 'боеприпасы', 'Патроны 7.62 мм', 22000, '1941-11-05');
INSERT INTO public.equipment VALUES (39, 13, 'боеприпасы', 'Патроны 7.62 мм (повтор.)', 3500, '1942-11-09');
INSERT INTO public.equipment VALUES (40, 21, 'боеприпасы', 'Реактивные снаряды М-13', 6000, '1943-01-20');
INSERT INTO public.equipment VALUES (41, 12, 'оружие', 'Винтовка СВТ-40', 320, '1941-10-18');
INSERT INTO public.equipment VALUES (42, 7, 'оружие', 'Пистолет-пулемёт ППШ-41', 480, '1942-04-02');
INSERT INTO public.equipment VALUES (43, 2, 'боеприпасы', 'Мины 82 мм', 26000, '1942-12-03');


--
-- Data for Name: equipment_assignment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment_assignment VALUES (1, 1, 1, '1942-03-02', 1);
INSERT INTO public.equipment_assignment VALUES (2, 1, 2, '1942-03-02', 120);
INSERT INTO public.equipment_assignment VALUES (3, 2, 3, '1943-01-12', 5);
INSERT INTO public.equipment_assignment VALUES (4, 4, 5, '1943-07-10', 1);
INSERT INTO public.equipment_assignment VALUES (5, 7, 4, '1942-11-15', 1);
INSERT INTO public.equipment_assignment VALUES (6, 8, 25, '1943-04-10', 1);
INSERT INTO public.equipment_assignment VALUES (7, 6, 7, '1943-05-05', 1);
INSERT INTO public.equipment_assignment VALUES (8, 9, 9, '1943-08-15', 1);
INSERT INTO public.equipment_assignment VALUES (9, 10, 26, '1943-07-10', 1);
INSERT INTO public.equipment_assignment VALUES (10, 11, 27, '1944-09-10', 1);
INSERT INTO public.equipment_assignment VALUES (11, 12, 12, '1944-03-01', 1);
INSERT INTO public.equipment_assignment VALUES (12, 13, 28, '1943-02-15', 1);
INSERT INTO public.equipment_assignment VALUES (13, 15, 29, '1942-09-15', 3);
INSERT INTO public.equipment_assignment VALUES (14, 7, 3, '1943-01-11', 2);
INSERT INTO public.equipment_assignment VALUES (15, 7, 14, '1943-01-12', 4);
INSERT INTO public.equipment_assignment VALUES (16, 2, 14, '1943-01-13', 3);
INSERT INTO public.equipment_assignment VALUES (17, 14, 41, '1941-10-25', 1);
INSERT INTO public.equipment_assignment VALUES (18, 59, 42, '1943-06-15', 1);
INSERT INTO public.equipment_assignment VALUES (19, 10, 26, '1945-01-20', 1);
INSERT INTO public.equipment_assignment VALUES (20, 68, 40, '1943-02-01', 12);


--
-- Data for Name: equipment_audit; Type: TABLE DATA; Schema: public; Owner: postgres
--



--
-- Data for Name: medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.medal VALUES (1, 'Герой Советского Союза', '1934-04-16', 'За личные или коллективные заслуги перед государством');
INSERT INTO public.medal VALUES (2, 'Орден Красной Звезды', '1930-04-06', 'За большие заслуги в обороне СССР');
INSERT INTO public.medal VALUES (3, 'Медаль "За отвагу"', '1938-10-17', 'За личное мужество в бою');
INSERT INTO public.medal VALUES (4, 'Орден Отечественной войны', '1942-05-20', 'За храбрость в бою');
INSERT INTO public.medal VALUES (5, 'Медаль "За оборону Москвы"', '1944-05-01', 'Участникам обороны Москвы');
INSERT INTO public.medal VALUES (6, 'Медаль "За оборону Сталинграда"', '1942-12-22', 'Защитникам Сталинграда');
INSERT INTO public.medal VALUES (7, 'Орден Славы', '1943-11-08', 'За личный подвиг');
INSERT INTO public.medal VALUES (8, 'Медаль "Партизану Отечественной войны"', '1943-02-02', 'Партизанам и подпольщикам');
INSERT INTO public.medal VALUES (9, 'Орден Ушакова', '1944-03-03', 'За морские операции');
INSERT INTO public.medal VALUES (10, 'Медаль "За взятие Берлина"', '1945-06-09', 'Участникам штурма Берлина');


--
-- Data for Name: military_service; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_service VALUES (1, 1, 1, '1941-08-05', NULL);
INSERT INTO public.military_service VALUES (2, 2, 2, '1942-05-05', '1943-01-15');
INSERT INTO public.military_service VALUES (3, 3, 2, '1942-05-10', '1942-11-20');
INSERT INTO public.military_service VALUES (4, 4, 3, '1943-01-25', '1944-04-20');
INSERT INTO public.military_service VALUES (5, 5, 1, '1942-02-01', '1942-11-15');
INSERT INTO public.military_service VALUES (6, 6, 5, '1942-08-05', NULL);
INSERT INTO public.military_service VALUES (7, 7, 2, '1942-09-05', '1943-02-02');
INSERT INTO public.military_service VALUES (8, 8, 4, '1943-03-15', '1945-04-30');
INSERT INTO public.military_service VALUES (9, 9, 7, '1942-04-01', '1945-05-01');
INSERT INTO public.military_service VALUES (10, 10, 8, '1943-07-05', NULL);
INSERT INTO public.military_service VALUES (11, 11, 9, '1944-09-01', '1945-03-15');
INSERT INTO public.military_service VALUES (12, 12, 10, '1944-01-15', '1945-02-10');
INSERT INTO public.military_service VALUES (13, 13, 3, '1943-01-25', '1944-12-01');
INSERT INTO public.military_service VALUES (14, 14, 12, '1941-10-20', '1942-06-25');
INSERT INTO public.military_service VALUES (15, 15, 5, '1942-08-05', '1945-04-30');
INSERT INTO public.military_service VALUES (16, 16, 1, '1942-08-05', '1943-03-15');
INSERT INTO public.military_service VALUES (17, 17, 19, '1943-09-20', '1944-05-09');
INSERT INTO public.military_service VALUES (18, 18, 13, '1942-09-10', '1942-11-28');
INSERT INTO public.military_service VALUES (19, 19, 14, '1941-12-10', '1945-01-15');
INSERT INTO public.military_service VALUES (20, 20, 15, '1942-11-15', '1945-05-10');
INSERT INTO public.military_service VALUES (21, 21, 16, '1943-04-20', '1944-11-30');
INSERT INTO public.military_service VALUES (22, 22, 17, '1942-10-01', '1943-02-02');
INSERT INTO public.military_service VALUES (23, 23, 9, '1942-07-25', '1944-08-20');
INSERT INTO public.military_service VALUES (24, 24, 19, '1943-08-01', '1944-06-06');
INSERT INTO public.military_service VALUES (25, 25, 20, '1944-02-01', '1945-05-09');
INSERT INTO public.military_service VALUES (26, 26, 21, '1942-09-05', '1943-11-12');
INSERT INTO public.military_service VALUES (27, 27, 22, '1943-04-20', '1945-05-09');
INSERT INTO public.military_service VALUES (28, 28, 23, '1943-06-10', '1943-07-25');
INSERT INTO public.military_service VALUES (29, 29, 22, '1942-11-15', '1943-07-22');
INSERT INTO public.military_service VALUES (30, 30, 25, '1942-02-05', '1945-05-09');
INSERT INTO public.military_service VALUES (31, 31, 26, '1942-07-05', '1943-02-02');
INSERT INTO public.military_service VALUES (32, 32, 17, '1943-02-01', '1944-02-05');
INSERT INTO public.military_service VALUES (33, 33, 2, '1942-05-15', '1945-05-09');
INSERT INTO public.military_service VALUES (34, 34, 29, '1943-04-25', '1944-06-06');
INSERT INTO public.military_service VALUES (35, 35, 30, '1943-08-05', '1945-04-30');
INSERT INTO public.military_service VALUES (36, 36, 26, '1942-07-10', '1943-11-20');
INSERT INTO public.military_service VALUES (37, 37, 17, '1942-05-25', '1942-05-27');
INSERT INTO public.military_service VALUES (38, 38, 28, '1943-03-05', '1945-02-01');
INSERT INTO public.military_service VALUES (39, 39, 12, '1941-10-25', '1942-07-02');
INSERT INTO public.military_service VALUES (40, 40, 30, '1943-08-10', '1944-12-10');
INSERT INTO public.military_service VALUES (41, 41, 18, '1942-05-25', '1945-05-09');
INSERT INTO public.military_service VALUES (42, 42, 1, '1942-01-12', '1942-01-28');
INSERT INTO public.military_service VALUES (43, 43, 3, '1943-01-22', '1945-05-09');
INSERT INTO public.military_service VALUES (44, 44, 18, '1942-05-25', '1942-08-24');
INSERT INTO public.military_service VALUES (45, 45, 18, '1942-05-25', '1944-09-01');
INSERT INTO public.military_service VALUES (46, 46, 28, '1942-05-15', '1945-05-09');
INSERT INTO public.military_service VALUES (47, 47, 28, '1942-05-15', '1944-11-20');
INSERT INTO public.military_service VALUES (48, 48, 11, '1942-08-05', '1942-08-29');
INSERT INTO public.military_service VALUES (49, 49, 11, '1942-08-05', '1943-02-10');
INSERT INTO public.military_service VALUES (50, 50, 11, '1942-08-10', '1943-04-01');
INSERT INTO public.military_service VALUES (51, 51, 12, '1941-10-15', '1942-03-19');
INSERT INTO public.military_service VALUES (52, 52, 3, '1943-01-25', '1945-05-09');
INSERT INTO public.military_service VALUES (53, 53, 3, '1943-01-25', '1944-10-10');
INSERT INTO public.military_service VALUES (54, 54, 16, '1943-04-20', '1944-12-15');
INSERT INTO public.military_service VALUES (55, 55, 4, '1943-03-18', '1945-05-09');
INSERT INTO public.military_service VALUES (56, 56, 4, '1943-03-20', '1945-05-09');
INSERT INTO public.military_service VALUES (57, 57, 5, '1942-08-10', '1945-05-09');
INSERT INTO public.military_service VALUES (58, 58, 5, '1942-08-15', '1944-07-01');
INSERT INTO public.military_service VALUES (59, 59, 7, '1941-09-10', '1944-01-30');
INSERT INTO public.military_service VALUES (60, 60, 8, '1943-04-20', '1945-05-09');
INSERT INTO public.military_service VALUES (61, 61, 8, '1943-04-25', '1945-05-09');
INSERT INTO public.military_service VALUES (62, 62, 10, '1944-01-15', '1945-05-09');
INSERT INTO public.military_service VALUES (63, 63, 13, '1942-09-05', '1945-05-09');
INSERT INTO public.military_service VALUES (64, 64, 13, '1942-09-10', '1945-05-09');
INSERT INTO public.military_service VALUES (65, 65, 14, '1941-12-10', '1942-03-25');
INSERT INTO public.military_service VALUES (66, 66, 15, '1941-07-05', '1945-05-09');
INSERT INTO public.military_service VALUES (67, 67, 20, '1943-06-10', '1945-05-09');
INSERT INTO public.military_service VALUES (68, 68, 21, '1942-09-05', '1945-05-09');
INSERT INTO public.military_service VALUES (69, 69, 23, '1943-05-20', '1945-05-09');
INSERT INTO public.military_service VALUES (70, 70, 25, '1942-02-10', '1945-05-09');
INSERT INTO public.military_service VALUES (71, 71, 29, '1943-04-25', '1945-05-09');
INSERT INTO public.military_service VALUES (72, 72, 31, '1942-03-10', '1945-05-09');
INSERT INTO public.military_service VALUES (73, 73, 31, '1942-03-15', '1945-05-09');


--
-- Data for Name: military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_unit VALUES (1, '316-я стрелковая дивизия', 'пехота', 'Москва', '1941-07-15', 85.5);
INSERT INTO public.military_unit VALUES (2, '62-я армия', 'общевойсковая', 'Сталинград', '1942-05-01', 92.3);
INSERT INTO public.military_unit VALUES (3, '1-я гвардейская танковая армия', 'танковые войска', 'Курск', '1943-01-20', 95.0);
INSERT INTO public.military_unit VALUES (4, '150-я стрелковая дивизия', 'пехота', 'Берлин', '1943-03-12', 97.8);
INSERT INTO public.military_unit VALUES (5, '16-я воздушная армия', 'авиация', 'Курск', '1942-08-01', 88.9);
INSERT INTO public.military_unit VALUES (6, '7-я гвардейская миномётная дивизия', 'реактивная артиллерия', 'Москва', '1941-10-05', 90.5);
INSERT INTO public.military_unit VALUES (7, '2-я ударная армия', 'общевойсковая', 'Ленинград', '1941-09-01', 75.2);
INSERT INTO public.military_unit VALUES (9, '3-я воздушная армия', 'авиация', 'Орёл', '1942-07-20', 85.0);
INSERT INTO public.military_unit VALUES (10, '106-я стрелковая дивизия', 'пехота', 'Кёнигсберг', '1944-01-10', 89.3);
INSERT INTO public.military_unit VALUES (11, '14-я отдельная штрафная рота', 'пехота', 'Ржев', '1942-08-01', 65.8);
INSERT INTO public.military_unit VALUES (12, '1-я морская бригада', 'морская пехота', 'Севастополь', '1941-10-10', 82.4);
INSERT INTO public.military_unit VALUES (13, 'Отдельная медико-санитарная рота', 'медицинская', 'Сталинград', '1942-09-01', 91.7);
INSERT INTO public.military_unit VALUES (14, '88-й отдельный лыжный батальон', 'лыжные войска', 'Ленинград', '1941-12-01', 73.9);
INSERT INTO public.military_unit VALUES (15, '101-й полк НКВД', 'спецназ', 'Москва', '1941-06-25', 96.2);
INSERT INTO public.military_unit VALUES (16, '369-й отдельный батальон морской пехоты', 'морская пехота', 'Керчь', '1943-04-15', 88.9);
INSERT INTO public.military_unit VALUES (19, '28-я дивизия народного ополчения', 'пехота', 'Ленинград', '1941-07-10', 69.8);
INSERT INTO public.military_unit VALUES (20, 'Отдельный отряд собак-истребителей танков', 'спецназ', 'Курск', '1943-06-01', 82.4);
INSERT INTO public.military_unit VALUES (21, '37-й гвардейский миномётный полк', 'реактивная артиллерия', 'Сталинград', '1942-09-01', 96.5);
INSERT INTO public.military_unit VALUES (22, 'Отдельный батальон связи №45', 'связисты', 'Москва', '1941-10-15', 85.2);
INSERT INTO public.military_unit VALUES (23, '225-й отдельный инженерный батальон', 'инженерные войска', 'Курск', '1943-05-10', 89.7);
INSERT INTO public.military_unit VALUES (25, '101-й учебный полк', 'резерв', 'Новосибирск', '1942-02-01', 68.3);
INSERT INTO public.military_unit VALUES (26, '64-я стрелковая дивизия', 'пехота', 'Сталинград', '1942-07-01', 92.4);
INSERT INTO public.military_unit VALUES (28, '46-й гвардейский ночной бомбардировочный полк', 'авиация', 'Краснодар', '1942-05-10', 96.7);
INSERT INTO public.military_unit VALUES (29, '101-й инженерно-сапёрный батальон', 'инженерные войска', 'Курск', '1943-04-20', 89.5);
INSERT INTO public.military_unit VALUES (30, 'Отдельный отряд собак-миноискателей', 'спецназ', 'Ленинград', '1943-08-01', 81.3);
INSERT INTO public.military_unit VALUES (17, '1-й отдельный чехословацкий батальон', 'пехота', 'Харьков', '1942-01-30', 85.0);
INSERT INTO public.military_unit VALUES (8, '8-я гвардейская армия', 'общевойсковая', 'Берлин', '1943-04-12', 98.5);
INSERT INTO public.military_unit VALUES (18, '586-й женский истребительный авиаполк', 'авиация', 'Сталинград', '1942-05-20', 94.1);
INSERT INTO public.military_unit VALUES (31, '95-я запасная стрелковая бригада', 'резерв', 'Саратов', '1942-03-01', NULL);


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.schema_migrations VALUES (1, '001_equipment_audit.sql', '2026-10-13 07:17:08.016423+00');
INSERT INTO public.schema_migrations VALUES (2, '002_battle_military_unit.sql', '2026-10-31 17:29:38.335855+00');
INSERT INTO public.schema_migrations VALUES (3, '003_military_service_id_seq.sql', '2026-11-23 14:55:40.392123+00');
INSERT INTO public.schema_migrations VALUES (4, '004_qa_data_hygiene.sql', '2027-01-01 17:13:49.034347+00');


--
-- Data for Name: soldier; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier VALUES (1, 'Иванов Алексей Петрович', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1941-08-01', 'стрелок');
INSERT INTO public.soldier VALUES (2, 'Смирнова Анна Васильевна', 1925, 'женский', 'старшина медицинской службы', 'медицинская служба', 'Ленинград', 'ранен', '1942-01-15', 'медсестра');
INSERT INTO public.soldier VALUES (3, 'Петров Дмитрий Иванович', 1918, 'мужской', 'сержант', 'артиллерия', 'Сталинград', 'убит', '1941-10-10', 'артиллерист');
INSERT INTO public.soldier VALUES (4, 'Козлов Николай Семёнович', 1920, 'мужской', 'лейтенант', 'танковые войска', 'Харьков', 'убит', '1941-09-10', 'танкист');
INSERT INTO public.soldier VALUES (5, 'Фёдорова Мария Ивановна', 1922, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'пропал без вести', '1942-01-20', 'санитар');
INSERT INTO public.soldier VALUES (6, 'Жуков Андрей Григорьевич', 1915, 'мужской', 'капитан', 'авиация', 'Минск', 'жив', '1941-06-22', 'лётчик');
INSERT INTO public.soldier VALUES (7, 'Павлов Яков Фёдорович', 1917, 'мужской', 'сержант', 'пехота', 'Сталинград', 'жив', '1942-09-01', 'стрелок');
INSERT INTO public.soldier VALUES (8, 'Зайцева Людмила Михайловна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'ранен', '1943-01-15', 'снайпер');
INSERT INTO public.soldier VALUES (9, 'Громов Михаил Сергеевич', 1919, 'мужской', 'старшина', 'инженерные войска', 'Свердловск', 'жив', '1942-03-12', 'сапёр');
INSERT INTO public.soldier VALUES (10, 'Орлова Вера Павловна', 1921, 'женский', 'младший сержант', 'связисты', 'Куйбышев', 'ранен', '1943-07-01', 'радист');
INSERT INTO public.soldier VALUES (11, 'Новиков Александр Иванович', 1924, 'мужской', 'ефрейтор', 'кавалерия', 'Ростов-на-Дону', 'убит', '1944-08-20', 'кавалерист');
INSERT INTO public.soldier VALUES (12, 'Васнецова Татьяна Дмитриевна', 1923, 'женский', 'сержант', 'разведка', 'Смоленск', 'пропал без вести', '1943-11-02', 'разведчик');
INSERT INTO public.soldier VALUES (13, 'Кузнецов Пётр Васильевич', 1916, 'мужской', 'майор', 'НКВД', 'Мурманск', 'жив', '1941-10-01', 'командир подразделения');
INSERT INTO public.soldier VALUES (14, 'Белов Алексей Николаевич', 1925, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'убит', '1941-10-15', 'морской пехотинец');
INSERT INTO public.soldier VALUES (15, 'Соколова Ольга Ивановна', 1920, 'женский', 'капитан медицинской службы', 'медицинская служба', 'Саратов', 'жив', '1942-06-15', 'хирург');
INSERT INTO public.soldier VALUES (16, 'Морозов Иван Кузьмич', 1914, 'мужской', 'полковник', 'артиллерия', 'Тула', 'жив', '1941-07-01', 'артиллерист');
INSERT INTO public.soldier VALUES (17, 'Волкова Елена Сергеевна', 1926, 'женский', 'ефрейтор', 'ПВО', 'Горький', 'ранен', '1943-09-15', 'зенитчик');
INSERT INTO public.soldier VALUES (18, 'Ткаченко Григорий Петрович', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'убит', '1942-09-05', 'стрелок');
INSERT INTO public.soldier VALUES (19, 'Беляев Павел Дмитриевич', 1912, 'мужской', 'подполковник', 'кавалерия', 'Куйбышев', 'жив', '1941-08-30', 'кавалерист');
INSERT INTO public.soldier VALUES (20, 'Семёнова Валентина Михайловна', 1920, 'женский', 'ефрейтор', 'связисты', 'Омск', 'пропал без вести', '1942-11-11', 'связист');
INSERT INTO public.soldier VALUES (21, 'Ковалёв Сергей Николаевич', 1925, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-02-01', 'танкист');
INSERT INTO public.soldier VALUES (22, 'Мельникова Галина Ивановна', 1924, 'женский', 'старший сержант', 'пехота', 'Сталинград', 'ранен', '1942-09-15', 'снайпер');
INSERT INTO public.soldier VALUES (23, 'Фёдоров Игорь Васильевич', 1913, 'мужской', 'полковник', 'авиация', 'Казань', 'убит', '1941-12-05', 'лётчик');
INSERT INTO public.soldier VALUES (24, 'Горбачёв Алексей Дмитриевич', 1926, 'мужской', 'рядовой', 'пехота', 'Воронеж', 'пропал без вести', '1943-07-22', 'стрелок');
INSERT INTO public.soldier VALUES (25, 'Сидорова Екатерина Петровна', 1921, 'женский', 'сержант', 'связисты', 'Горький', 'жив', '1944-01-10', 'радист');
INSERT INTO public.soldier VALUES (26, 'Смирнов Василий Иванович', 1911, 'мужской', 'генерал-майор', 'артиллерия', 'Киев', 'убит', '1941-09-01', 'артиллерист');
INSERT INTO public.soldier VALUES (27, 'Крылова Надежда Фёдоровна', 1925, 'женский', 'рядовой', 'медицинская служба', 'Челябинск', 'жив', '1943-04-12', 'санитар');
INSERT INTO public.soldier VALUES (28, 'Орлов Денис Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Горький', 'пропал без вести', '1943-06-01', 'стрелок');
INSERT INTO public.soldier VALUES (29, 'Жукова Елена Викторовна', 1923, 'женский', 'младший сержант', 'связисты', 'Горький', 'ранен', '1942-11-07', 'радист');
INSERT INTO public.soldier VALUES (30, 'Гришин Алексей Петрович', 1918, 'мужской', 'капитан', 'инженерные войска', 'Харьков', 'жив', '1941-07-01', 'инженер');
INSERT INTO public.soldier VALUES (31, 'Ткаченко Иван Григорьевич', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Харьков', 'жив', '1941-08-15', 'танкист');
INSERT INTO public.soldier VALUES (32, 'Воронцова Лидия Павловна', 1924, 'женский', 'сержант', 'пехота', 'Ленинград', 'убит', '1943-01-20', 'снайпер');
INSERT INTO public.soldier VALUES (33, 'Жуковский Виктор Михайлович', 1915, 'мужской', 'полковник', 'артиллерия', 'Киев', 'пропал без вести', '1941-09-01', 'артиллерист');
INSERT INTO public.soldier VALUES (34, 'Морозова Анна Сергеевна', 1922, 'женский', 'ефрейтор', 'связисты', 'Ташкент', 'ранен', '1942-07-10', 'радист');
INSERT INTO public.soldier VALUES (35, 'Кузнецов Артём Игоревич', 1926, 'мужской', 'рядовой', 'пехота', 'Сталинград', 'жив', '1943-02-01', 'стрелок');
INSERT INTO public.soldier VALUES (36, 'Соколовская Надежда Викторовна', 1923, 'женский', 'майор медицинской службы', 'медицинская служба', 'Москва', 'жив', '1941-10-15', 'хирург');
INSERT INTO public.soldier VALUES (37, 'Белов Дмитрий Николаевич', 1917, 'мужской', 'капитан', 'инженерные войска', 'Новосибирск', 'убит', '1942-05-20', 'инженер');
INSERT INTO public.soldier VALUES (38, 'Громова Екатерина Ивановна', 1925, 'женский', 'младший сержант', 'ПВО', 'Горький', 'жив', '1943-03-01', 'зенитчик');
INSERT INTO public.soldier VALUES (39, 'Фролов Павел Сергеевич', 1923, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'пропал без вести', '1941-10-18', 'морской пехотинец');
INSERT INTO public.soldier VALUES (40, 'Ковалёва Ольга Дмитриевна', 1921, 'женский', 'сержант', 'разведка', 'Ташкент', 'ранен', '1942-09-05', 'разведчик');
INSERT INTO public.soldier VALUES (41, 'Иванова Светлана Николаевна', 1923, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'жив', '1942-05-01', 'лётчик');
INSERT INTO public.soldier VALUES (42, 'Иванов Сергей Викторович', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Свердловск', 'убит', '1942-01-10', 'танкист');
INSERT INTO public.soldier VALUES (43, 'Ивановский Виктор Олегович', 1921, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-10', 'танкист');
INSERT INTO public.soldier VALUES (44, 'Литвяк Лидия Владимировна', 1921, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'убит', '1942-05-22', 'лётчик');
INSERT INTO public.soldier VALUES (45, 'Буданова Екатерина Васильевна', 1916, 'женский', 'старший лейтенант', 'авиация', 'Саратов', 'ранен', '1942-05-22', 'лётчик');
INSERT INTO public.soldier VALUES (46, 'Никулина Евдокия Андреевна', 1917, 'женский', 'гвардии капитан', 'авиация', 'Куйбышев', 'жив', '1942-05-12', 'лётчик');
INSERT INTO public.soldier VALUES (47, 'Распопова Нина Максимовна', 1913, 'женский', 'лейтенант', 'авиация', 'Омск', 'ранен', '1942-05-12', 'лётчик');
INSERT INTO public.soldier VALUES (48, 'Сидоров Василий Павлович', 1919, 'мужской', 'рядовой', 'пехота', 'Горький', 'убит', '1942-08-02', 'стрелок');
INSERT INTO public.soldier VALUES (49, 'Крылов Андрей Фёдорович', 1922, 'мужской', 'ефрейтор', 'инженерные войска', 'Тула', 'ранен', '1942-08-02', 'сапёр');
INSERT INTO public.soldier VALUES (50, 'Захаров Илья Константинович', 1921, 'мужской', 'младший сержант', 'пехота', 'Саратов', 'жив', '1942-08-05', 'стрелок');
INSERT INTO public.soldier VALUES (51, 'Борисов Фёдор Петрович', 1919, 'мужской', 'старшина', 'морская пехота', 'Сталинград', 'убит', '1941-10-12', 'морской пехотинец');
INSERT INTO public.soldier VALUES (52, 'Сорокин Владимир Иванович', 1921, 'мужской', 'старший лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-22', 'танкист');
INSERT INTO public.soldier VALUES (53, 'Михайлов Олег Сергеевич', 1922, 'мужской', 'сержант', 'танковые войска', 'Свердловск', 'ранен', '1943-01-22', 'механик-водитель');
INSERT INTO public.soldier VALUES (54, 'Егоров Павел Николаевич', 1920, 'мужской', 'сержант', 'морская пехота', 'Краснодар', 'жив', '1943-04-16', 'морской пехотинец');
INSERT INTO public.soldier VALUES (55, 'Денисов Максим Игоревич', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1943-03-14', 'стрелок');
INSERT INTO public.soldier VALUES (56, 'Алексеева Наталья Петровна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'жив', '1943-03-18', 'снайпер');
INSERT INTO public.soldier VALUES (57, 'Комаров Дмитрий Алексеевич', 1918, 'мужской', 'капитан', 'авиация', 'Казань', 'жив', '1942-08-05', 'лётчик');
INSERT INTO public.soldier VALUES (58, 'Фомин Виктор Степанович', 1920, 'мужской', 'лейтенант', 'авиация', 'Куйбышев', 'ранен', '1942-08-10', 'штурман');
INSERT INTO public.soldier VALUES (59, 'Гусев Николай Васильевич', 1919, 'мужской', 'сержант', 'пехота', 'Ленинград', 'жив', '1941-09-05', 'стрелок');
INSERT INTO public.soldier VALUES (60, 'Попов Игорь Дмитриевич', 1921, 'мужской', 'старший лейтенант', 'пехота', 'Сталинград', 'жив', '1943-04-15', 'командир роты');
INSERT INTO public.soldier VALUES (61, 'Тихонова Анна Григорьевна', 1923, 'женский', 'рядовой', 'медицинская служба', 'Воронеж', 'жив', '1943-04-20', 'санитар');
INSERT INTO public.soldier VALUES (62, 'Романов Алексей Семёнович', 1922, 'мужской', 'сержант', 'пехота', 'Омск', 'жив', '1944-01-12', 'стрелок');
INSERT INTO public.soldier VALUES (63, 'Киселёва Вера Николаевна', 1924, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'жив', '1942-09-02', 'медсестра');
INSERT INTO public.soldier VALUES (64, 'Медведева Ирина Павловна', 1923, 'женский', 'старшина', 'медицинская служба', 'Казань', 'жив', '1942-09-05', 'санинструктор');
INSERT INTO public.soldier VALUES (65, 'Карпов Степан Ильич', 1920, 'мужской', 'сержант', 'разведка', 'Свердловск', 'убит', '1941-12-05', 'разведчик');
INSERT INTO public.soldier VALUES (66, 'Лебедев Константин Петрович', 1919, 'мужской', 'лейтенант', 'НКВД', 'Москва', 'жив', '1941-07-01', 'стрелок');
INSERT INTO public.soldier VALUES (67, 'Марков Евгений Андреевич', 1921, 'мужской', 'ефрейтор', 'пехота', 'Курск', 'жив', '1943-06-05', 'вожатый-кинолог');
INSERT INTO public.soldier VALUES (68, 'Куликов Сергей Иванович', 1919, 'мужской', 'старший сержант', 'артиллерия', 'Сталинград', 'жив', '1942-09-02', 'артиллерист');
INSERT INTO public.soldier VALUES (69, 'Савельев Роман Олегович', 1922, 'мужской', 'рядовой', 'инженерные войска', 'Горький', 'жив', '1943-05-15', 'сапёр');
INSERT INTO public.soldier VALUES (70, 'Давыдов Юрий Михайлович', 1923, 'мужской', 'младший сержант', 'пехота', 'Новосибирск', 'жив', '1942-02-05', 'инструктор');
INSERT INTO public.soldier VALUES (71, 'Антонов Глеб Викторович', 1921, 'мужской', 'сержант', 'инженерные войска', 'Челябинск', 'жив', '1943-04-22', 'сапёр');
INSERT INTO public.soldier VALUES (72, 'Власов Артём Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'жив', '1942-03-05', 'стрелок');
INSERT INTO public.soldier VALUES (73, 'Ершова Мария Алексеевна', 1923, 'женский', 'ефрейтор', 'связисты', 'Саратов', 'жив', '1942-03-10', 'связист');


--
-- Data for Name: soldier_medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier_medal VALUES (7, 1, '1943-02-05');
INSERT INTO public.soldier_medal VALUES (8, 3, '1943-05-20');
INSERT INTO public.soldier_medal VALUES (6, 2, '1942-11-07');
INSERT INTO public.soldier_medal VALUES (9, 4, '1943-09-01');
INSERT INTO public.soldier_medal VALUES (10, 7, '1944-02-15');
INSERT INTO public.soldier_medal VALUES (11, 2, '1944-09-05');
INSERT INTO public.soldier_medal VALUES (12, 8, '1944-07-20');
INSERT INTO public.soldier_medal VALUES (13, 1, '1945-01-10');
INSERT INTO public.soldier_medal VALUES (15, 5, '1944-05-05');
INSERT INTO public.soldier_medal VALUES (1, 3, '1942-08-14');
INSERT INTO public.soldier_medal VALUES (2, 4, '1943-03-22');
INSERT INTO public.soldier_medal VALUES (3, 3, '1942-09-15');
INSERT INTO public.soldier_medal VALUES (14, 3, '1942-05-10');
INSERT INTO public.soldier_medal VALUES (1, 2, '1943-05-10');
INSERT INTO public.soldier_medal VALUES (1, 5, '1944-05-15');
INSERT INTO public.soldier_medal VALUES (16, 2, '1943-02-20');
INSERT INTO public.soldier_medal VALUES (16, 3, '1942-12-01');
INSERT INTO public.soldier_medal VALUES (42, 3, '1942-01-25');
INSERT INTO public.soldier_medal VALUES (2, 6, '1943-01-10');
INSERT INTO public.soldier_medal VALUES (7, 6, '1943-01-28');
INSERT INTO public.soldier_medal VALUES (4, 2, '1943-08-25');
INSERT INTO public.soldier_medal VALUES (13, 3, '1943-09-10');
INSERT INTO public.soldier_medal VALUES (13, 4, '1944-03-15');
INSERT INTO public.soldier_medal VALUES (4, 3, '1943-09-15');
INSERT INTO public.soldier_medal VALUES (6, 4, '1943-08-30');
INSERT INTO public.soldier_medal VALUES (15, 2, '1943-10-05');


--
-- Name: equipment_audit_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.equipment_audit_id_seq', 64, true);


--
-- Name: military_service_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.military_service_id_seq', 74, false);


--
-- Name: schema_migrations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.schema_migrations_id_seq', 4, true);


--
-- Name: battle_enemy_unit battle_enemy_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_pkey PRIMARY KEY (battle_id, enemy_unit_id);


--
-- Name: battle_military_unit battle_military_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_pkey PRIMARY KEY (battle_id, unit_id);


--
-- Name: battle battle_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle
    ADD CONSTRAINT battle_pkey PRIMARY KEY (id);


--
-- Name: enemy_unit enemy_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.enemy_unit
    ADD CONSTRAINT enemy_unit_pkey PRIMARY KEY (id);


--
-- Name: equipment_assignment equipment_assignment_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_pkey PRIMARY KEY (id);


--
-- Name: equipment_audit equipment_audit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_audit
    ADD CONSTRAINT equipment_audit_pkey PRIMARY KEY (id);


--
-- Name: equipment equipment_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment
    ADD CONSTRAINT equipment_pkey PRIMARY KEY (id);


--
-- Name: medal medal_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.medal
    ADD CONSTRAINT medal_pkey PRIMARY KEY (id);


--
-- Name: military_service military_service_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_pkey PRIMARY KEY (id);


--
-- Name: military_unit military_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_unit
    ADD CONSTRAINT military_unit_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_version_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_version_key UNIQUE (version);


--
-- Name: soldier_medal soldier_medal_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_pkey PRIMARY KEY (soldier_id, medal_id);


--
-- Name: soldier soldier_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier
    ADD CONSTRAINT soldier_pkey PRIMARY KEY (id);


--
-- Name: idx_battle_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_battle_date ON public.battle USING btree (start_date, end_date);


--
-- Name: idx_destruction_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_destruction_date ON public.enemy_unit USING btree (destruction_date);


--
-- Name: idx_enemy_commanders; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_commanders ON public.enemy_unit USING hash (commander);


--
-- Name: idx_enemy_location; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_location ON public.enemy_unit USING btree (location);


--
-- Name: idx_enemy_unit_type; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_unit_type ON public.enemy_unit USING btree (unit_type);


--
-- Name: idx_soldier_name; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_soldier_name ON public.soldier USING btree (full_name);


--
-- Name: battle_enemy_unit battle_enemy_unit_battle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_battle_id_fkey FOREIGN KEY (battle_id) REFERENCES public.battle(id);


--
-- Name: battle_enemy_unit battle_enemy_unit_enemy_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_enemy_unit_id_fkey FOREIGN KEY (enemy_unit_id) REFERENCES public.enemy_unit(id);


--
-- Name: battle_military_unit battle_military_unit_battle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_battle_id_fkey FOREIGN KEY (battle_id) REFERENCES public.battle(id) ON DELETE CASCADE;


--
-- Name: battle_military_unit battle_military_unit_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id) ON DELETE CASCADE;


--
-- Name: equipment_assignment equipment_assignment_equipment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_equipment_id_fkey FOREIGN KEY (equipment_id) REFERENCES public.equipment(id);


--
-- Name: equipment_assignment equipment_assignment_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: equipment equipment_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment
    ADD CONSTRAINT equipment_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id);


--
-- Name: military_service military_service_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: military_service military_service_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id);


--
-- Name: soldier_medal soldier_medal_medal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_medal_id_fkey FOREIGN KEY (medal_id) REFERENCES public.medal(id);


--
-- Name: soldier_medal soldier_medal_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT ALL ON SCHEMA public TO sql_runner;


--
-- Name: TABLE battle; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle TO sql_runner;


--
-- Name: TABLE battle_enemy_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle_enemy_unit TO sql_runner;


--
-- Name: TABLE battle_military_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle_military_unit TO sql_runner;


--
-- Name: TABLE enemy_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.enemy_unit TO sql_runner;


--
-- Name: TABLE equipment; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment TO sql_runner;


--
-- Name: TABLE equipment_assignment; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment_assignment TO sql_runner;


--
-- Name: TABLE equipment_audit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment_audit TO sql_runner;


--
-- Name: SEQUENCE equipment_audit_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.equipment_audit_id_seq TO sql_runner;


--
-- Name: TABLE medal; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.medal TO sql_runner;


--
-- Name: TABLE military_service; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.military_service TO sql_runner;


--
-- Name: SEQUENCE military_service_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.military_service_id_seq TO sql_runner;


--
-- Name: TABLE military_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.military_unit TO sql_runner;


--
-- Name: TABLE schema_migrations; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.schema_migrations TO sql_runner;


--
-- Name: SEQUENCE schema_migrations_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.schema_migrations_id_seq TO sql_runner;


--
-- Name: TABLE soldier; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.soldier TO sql_runner;


--
-- Name: TABLE soldier_medal; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.soldier_medal TO sql_runner;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES  TO sql_runner;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES  TO sql_runner;


--
-- PostgreSQL database dump complete
--

