----------------------------------------------------------------------------------
-- nbody_accel: akcelerator za racunanje ubrzanja u sistemu N tela.
--
-- INTERFEJS JE ZADAT I NE SME SE MENJATI (koriste ga testbench nbody_tb.vhd i
-- omotac nbody_bd_wrapper.vhd za drugu fazu). Arhitekturu pisu studenti.
--
-- Formati su zadati konstantama u paketu nbody_pkg (tekst zadatka, odeljak 4.3):
--   x_in, y_in     : Q2.16 sa znakom  (C_POS_BW = 18 bita)
--   m_in           : Q0.24 bez znaka  (C_M_BW = 24 bita), G je vec uracunato u masu
--   eps2           : Q6.24 bez znaka  (C_R2_BW = 30 bita)
--   ax_out, ay_out : Q12.20 sa znakom (C_A_BW = 32 bita)
-- U arhitekturi ne sme biti brojeva koji zavise od formata, vec samo konstante iz paketa.
--
-- Memorije x, y i m citaju se istom adresom rd_addr; podatak je dostupan na
-- x_in, y_in i m_in dva takta posle postavljanja adrese (memorije imaju izlazni
-- registar, HIGH_PERFORMANCE), a rd_en mora biti '1' u oba takta.
-- Rezultat za telo i upisuje se postavljanjem wr_en = '1' u trajanju jednog
-- takta, uz wr_addr = i i vrednosti na ax_out i ay_out.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.nbody_pkg.all;

entity nbody_accel is
    generic (
        G_ADDR_BW : natural := 10          -- najveci broj tela je 2^G_ADDR_BW
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;          -- sinhroni reset, aktivan na '1'
        -- upravljanje i status
        start    : in  std_logic;          -- obrada pocinje na rastucu ivicu
        n_bodies : in  std_logic_vector(G_ADDR_BW downto 0);  -- broj tela, 1 .. 2^G_ADDR_BW
        eps2     : in  std_logic_vector(C_R2_BW-1 downto 0);  -- eps^2
        busy     : out std_logic;          -- '1' dok traje obrada
        done     : out std_logic;          -- '1' od zavrsetka obrade do sledeceg starta
        cycles   : out std_logic_vector(31 downto 0);         -- broj taktova poslednje obrade
        -- citanje ulaznih memorija (kasnjenje dva takta, rd_en aktivan u oba)
        rd_en    : out std_logic;
        rd_addr  : out std_logic_vector(G_ADDR_BW-1 downto 0);
        x_in     : in  std_logic_vector(C_POS_BW-1 downto 0);
        y_in     : in  std_logic_vector(C_POS_BW-1 downto 0);
        m_in     : in  std_logic_vector(C_M_BW-1 downto 0);
        -- upis rezultata
        wr_en    : out std_logic;
        wr_addr  : out std_logic_vector(G_ADDR_BW-1 downto 0);
        ax_out   : out std_logic_vector(C_A_BW-1 downto 0);
        ay_out   : out std_logic_vector(C_A_BW-1 downto 0)
    );
end nbody_accel;

architecture Behavioral of nbody_accel is
begin
    -- OVDE NAPISATI ARHITEKTURU AKCELERATORA
end Behavioral;
