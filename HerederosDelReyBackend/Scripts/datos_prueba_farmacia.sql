/* =====================================================================
   HEREDEROS DEL REY - DATOS DE PRUEBA PARA FARMACIA
   ---------------------------------------------------------------------
   Base de datos: HDR3 (SQL Server)

   Qué hace:
     1. BORRA los datos de operación y catálogo:
        pagos, ventas, gastos, cajas, compras, lotes, inventario,
        imágenes, productos, marcas, categorías, clientes y proveedores.
        CONSERVA sucursales y usuarios.
     2. Usa las 3 primeras sucursales activas.
     3. Crea vendedor1, vendedor2 y vendedor3 (uno por sucursal) con la
        MISMA contraseña que el usuario administrador (copia su hash).
     4. Carga un catálogo de farmacia (~135 productos), proveedores,
        200 clientes, compras con lotes, cajas diarias, ~1000 ventas
        (contado y crédito con abonos), gastos e inventario por sucursal,
        todo coherente: stock = suma de lotes, lotes descontados por las
        ventas (FEFO), cajas con sus pagos y gastos.
     5. Historial: últimos 6 meses hasta hoy. La caja de hoy queda ABIERTA.

   Incluye a propósito, para probar las vistas:
     - Lotes vencidos con stock, críticos (<= 7 días) y en alerta (<= 30 días).
     - Productos con stock bajo el mínimo.
     - Créditos pendientes (algunos ya vencidos) y créditos pagados con abono.

   IMPORTANTE: en este sistema Estado = 0 significa ACTIVO.

   Todo corre en una transacción: si algo falla, no cambia nada.
   ===================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRANSACTION;

DECLARE @CantidadVentas int  = 1000;
DECLARE @Ahora   datetime    = GETDATE();
DECLARE @Hoy     date        = CAST(GETDATE() AS date);
DECLARE @Inicio  date        = DATEADD(MONTH, -6, CAST(GETDATE() AS date));

/* =====================================================================
   1. VALIDACIONES PREVIAS
   ===================================================================== */

IF OBJECT_ID('tempdb..#Suc') IS NOT NULL DROP TABLE #Suc;

SELECT TOP (3)
       ROW_NUMBER() OVER (ORDER BY Id) AS n,
       Id                              AS IdSucursal,
       CAST(NULL AS int)               AS IdUsuario
INTO   #Suc
FROM   dbo.Sucursales
WHERE  Estado = 0
ORDER  BY Id;

IF (SELECT COUNT(*) FROM #Suc) < 3
    THROW 50001, N'Se necesitan 3 sucursales activas (Estado = 0) en la tabla Sucursales.', 1;

DECLARE @HashAdmin nvarchar(500) =
(
    SELECT TOP (1) PasswordHash
    FROM   dbo.Usuarios
    WHERE  UPPER(LTRIM(RTRIM(Rol))) IN ('ADMINISTRADOR', 'ADMIN')
    ORDER  BY CASE WHEN Estado = 0 THEN 0 ELSE 1 END, Id
);

IF @HashAdmin IS NULL
    THROW 50002, N'No se encontró un usuario administrador para copiar su contraseña.', 1;

/* =====================================================================
   2. LIMPIEZA (conserva Sucursales y Usuarios)
   ===================================================================== */

DELETE FROM dbo.Pagos;
DELETE FROM dbo.DetalleVentas;
DELETE FROM dbo.Ventas;
DELETE FROM dbo.Gastos;
DELETE FROM dbo.Caja;
DELETE FROM dbo.DetalleCompras;
DELETE FROM dbo.Compras;
DELETE FROM dbo.Lotes;
DELETE FROM dbo.InventarioSucursal;
DELETE FROM dbo.ImagenesProductos;
DELETE FROM dbo.Productos;
DELETE FROM dbo.Marcas;
DELETE FROM dbo.Categorias;
DELETE FROM dbo.Clientes;
DELETE FROM dbo.Proveedores;

/* =====================================================================
   3. VENDEDORES (uno por sucursal)
   ===================================================================== */

DECLARE @Vend TABLE (n int, Usuario nvarchar(50), Nombres nvarchar(120), Apellidos nvarchar(120), Telefono nvarchar(30));
INSERT INTO @Vend VALUES
 (1, N'vendedor1', N'Lucía',    N'Fernández Rocha', N'71234561'),
 (2, N'vendedor2', N'Carlos',   N'Mamani Quispe',   N'72345672'),
 (3, N'vendedor3', N'Gabriela', N'Vargas Torrez',   N'63456783');

INSERT INTO dbo.Usuarios (IdSucursal, Nombres, Apellidos, Rol, Usuario, PasswordHash, Telefono, Correo, Foto, Estado, FechaRegistro)
SELECT s.IdSucursal, v.Nombres, v.Apellidos, 'VENDEDOR', v.Usuario, @HashAdmin, v.Telefono,
       v.Usuario + N'@herederosdelrey.bo', NULL, 0, DATEADD(DAY, -10, CAST(@Inicio AS datetime))
FROM   @Vend v
JOIN   #Suc  s ON s.n = v.n
WHERE  NOT EXISTS (SELECT 1 FROM dbo.Usuarios u WHERE u.Usuario = v.Usuario);

-- Si ya existían (otra corrida del script), se dejan activos y en su sucursal.
UPDATE u
SET    u.IdSucursal = s.IdSucursal, u.Estado = 0, u.Rol = 'VENDEDOR'
FROM   dbo.Usuarios u
JOIN   @Vend v ON v.Usuario = u.Usuario
JOIN   #Suc  s ON s.n = v.n;

UPDATE s
SET    s.IdUsuario = u.Id
FROM   #Suc s
JOIN   @Vend v ON v.n = s.n
JOIN   dbo.Usuarios u ON u.Usuario = v.Usuario;

/* =====================================================================
   4. CATEGORÍAS, MARCAS Y PROVEEDORES
   ===================================================================== */

DECLARE @RegCatalogo datetime = DATEADD(DAY, -7, CAST(@Inicio AS datetime));

INSERT INTO dbo.Categorias (Nombre, Descripcion, Estado, FechaRegistro) VALUES
 (N'Analgésicos y antipiréticos', N'Alivio del dolor y la fiebre', 0, @RegCatalogo),
 (N'Antiinflamatorios',           N'Antiinflamatorios no esteroideos y relajantes', 0, @RegCatalogo),
 (N'Antibióticos',                N'Venta con receta médica', 0, @RegCatalogo),
 (N'Antigripales y respiratorio', N'Resfrío, tos y vías respiratorias', 0, @RegCatalogo),
 (N'Gastrointestinal',            N'Estómago, digestión y diarrea', 0, @RegCatalogo),
 (N'Vitaminas y suplementos',     N'Vitaminas, minerales y suplementos', 0, @RegCatalogo),
 (N'Dermatológicos',              N'Cremas, ungüentos y cuidado de la piel', 0, @RegCatalogo),
 (N'Cardiovascular',              N'Presión arterial y colesterol', 0, @RegCatalogo),
 (N'Diabetes',                    N'Control de glucosa e insumos', 0, @RegCatalogo),
 (N'Antialérgicos',               N'Alergias y antihistamínicos', 0, @RegCatalogo),
 (N'Oftálmicos y óticos',         N'Gotas para ojos y oídos', 0, @RegCatalogo),
 (N'Cuidado personal e higiene',  N'Higiene diaria y cuidado personal', 0, @RegCatalogo),
 (N'Material de curación',        N'Gasas, vendas, jeringas y antisépticos', 0, @RegCatalogo),
 (N'Bebé y maternidad',           N'Pañales, fórmulas y cuidado del bebé', 0, @RegCatalogo),
 (N'Equipos y accesorios',        N'Equipos médicos de uso en casa', 0, @RegCatalogo);

INSERT INTO dbo.Marcas (Nombre, Descripcion, Estado, FechaRegistro) VALUES
 (N'INTI', NULL, 0, @RegCatalogo), (N'Vita', NULL, 0, @RegCatalogo), (N'Bagó', NULL, 0, @RegCatalogo),
 (N'Bayer', NULL, 0, @RegCatalogo), (N'Cofar', NULL, 0, @RegCatalogo), (N'Terbol', NULL, 0, @RegCatalogo),
 (N'Genfar', NULL, 0, @RegCatalogo), (N'MK', NULL, 0, @RegCatalogo), (N'Sanofi', NULL, 0, @RegCatalogo),
 (N'Abbott', NULL, 0, @RegCatalogo), (N'Pfizer', NULL, 0, @RegCatalogo), (N'Roemmers', NULL, 0, @RegCatalogo),
 (N'Colgate', NULL, 0, @RegCatalogo), (N'Johnson & Johnson', NULL, 0, @RegCatalogo), (N'Huggies', NULL, 0, @RegCatalogo),
 (N'Nestlé', NULL, 0, @RegCatalogo), (N'Omron', NULL, 0, @RegCatalogo), (N'3M', NULL, 0, @RegCatalogo),
 (N'Genérico', N'Productos sin marca comercial', 0, @RegCatalogo);

INSERT INTO dbo.Proveedores (Nombre, Contacto, Nit, Telefono, Correo, Direccion, Observacion, Estado, FechaRegistro) VALUES
 (N'Distribuidora Farmacéutica Andina S.R.L.', N'Marcelo Rojas',    N'1023456021', N'76543210', N'ventas@dfandina.bo',     N'Av. Blanco Galindo km 4',          N'Entrega semanal',            0, @RegCatalogo),
 (N'Droguería Central Boliviana S.A.',         N'Patricia Salazar', N'1034567022', N'77654321', N'pedidos@dcboliviana.bo', N'Calle Junín 845',                  N'Crédito a 30 días',          0, @RegCatalogo),
 (N'Importadora Médica del Valle',             N'Rodrigo Herrera',  N'1045678023', N'70765432', N'contacto@imvalle.bo',    N'Av. América 1220',                 NULL,                          0, @RegCatalogo),
 (N'Laboratorios Unidos Distribución',         N'Silvia Castro',    N'1056789024', N'71876543', N'silvia@labunidos.bo',    N'Zona Industrial, calle 3',         N'Antibióticos y genéricos',   0, @RegCatalogo),
 (N'Comercial Salud Total S.R.L.',             N'Freddy Limachi',   N'1067890025', N'72987654', N'saludtotal@gmail.com',   N'Av. Petrolera km 2',               NULL,                          0, @RegCatalogo),
 (N'Distribuidora Vida Sana',                  N'Ximena Aguilar',   N'1078901026', N'73098765', N'vidasana@gmail.com',     N'Calle Sucre 312',                  N'Vitaminas y suplementos',    0, @RegCatalogo),
 (N'Insumos Médicos Integrales',               N'Wilson Apaza',     N'1089012027', N'74109876', N'imi.ventas@gmail.com',   N'Av. Ayacucho 1540',                N'Material de curación',       0, @RegCatalogo),
 (N'Higiene y Bebé Distribuciones',            N'Mariela Choque',   N'1090123028', N'65210987', N'hybdistribuciones@gmail.com', N'Av. Circunvalación 980',      N'Pañales y cuidado personal', 0, @RegCatalogo);

/* =====================================================================
   5. PRODUCTOS (todos controlan inventario y manejan lotes)
   ===================================================================== */

DECLARE @P TABLE (
    Codigo nvarchar(50), Nombre nvarchar(200), Generico nvarchar(200),
    Categoria nvarchar(120), Marca nvarchar(120),
    PrecioCompra decimal(18,2), PrecioVenta decimal(18,2), Vence bit);

INSERT INTO @P VALUES
-- Analgésicos y antipiréticos
 (N'MED-001', N'Paracetamol 500 mg x 10 comprimidos',        N'Paracetamol',             N'Analgésicos y antipiréticos', N'INTI',     2.80,   4.00, 1),
 (N'MED-002', N'Paracetamol jarabe 120 mg/5 ml x 120 ml',    N'Paracetamol',             N'Analgésicos y antipiréticos', N'Vita',     9.50,  14.00, 1),
 (N'MED-003', N'Paracetamol gotas 100 mg/ml x 15 ml',        N'Paracetamol',             N'Analgésicos y antipiréticos', N'INTI',     8.00,  12.00, 1),
 (N'MED-004', N'Aspirina 500 mg x 10 comprimidos',           N'Ácido acetilsalicílico',  N'Analgésicos y antipiréticos', N'Bayer',    6.00,   9.00, 1),
 (N'MED-005', N'Aspirina Protect 100 mg x 30 comprimidos',   N'Ácido acetilsalicílico',  N'Analgésicos y antipiréticos', N'Bayer',   18.00,  26.00, 1),
 (N'MED-006', N'Metamizol 500 mg x 10 comprimidos',          N'Metamizol sódico',        N'Analgésicos y antipiréticos', N'Cofar',    4.00,   6.00, 1),
 (N'MED-007', N'Metamizol 1 g/2 ml ampolla',                 N'Metamizol sódico',        N'Analgésicos y antipiréticos', N'Cofar',    3.00,   5.00, 1),
 (N'MED-008', N'Ketorolaco 10 mg x 10 comprimidos',          N'Ketorolaco',              N'Analgésicos y antipiréticos', N'Genfar',   6.50,  10.00, 1),
 (N'MED-009', N'Tramadol 50 mg x 10 cápsulas',               N'Tramadol',                N'Analgésicos y antipiréticos', N'Bagó',    14.00,  21.00, 1),
 (N'MED-010', N'Migradorixina x 10 comprimidos',             N'Clonixinato + ergotamina', N'Analgésicos y antipiréticos', N'Bagó',   16.00,  24.00, 1),
-- Antiinflamatorios
 (N'MED-011', N'Ibuprofeno 400 mg x 10 comprimidos',         N'Ibuprofeno',              N'Antiinflamatorios', N'Bagó',      4.50,   7.00, 1),
 (N'MED-012', N'Ibuprofeno 600 mg x 10 comprimidos',         N'Ibuprofeno',              N'Antiinflamatorios', N'INTI',      6.00,   9.00, 1),
 (N'MED-013', N'Ibuprofeno suspensión 100 mg/5 ml x 100 ml', N'Ibuprofeno',              N'Antiinflamatorios', N'INTI',     11.00,  16.50, 1),
 (N'MED-014', N'Diclofenaco 50 mg x 10 comprimidos',         N'Diclofenaco sódico',      N'Antiinflamatorios', N'Terbol',    3.50,   5.50, 1),
 (N'MED-015', N'Diclofenaco gel 1% x 50 g',                  N'Diclofenaco dietilamina', N'Antiinflamatorios', N'Genfar',   12.00,  18.00, 1),
 (N'MED-016', N'Naproxeno 550 mg x 10 comprimidos',          N'Naproxeno sódico',        N'Antiinflamatorios', N'Roemmers',  9.00,  14.00, 1),
 (N'MED-017', N'Meloxicam 15 mg x 10 comprimidos',           N'Meloxicam',               N'Antiinflamatorios', N'MK',        8.00,  12.50, 1),
 (N'MED-018', N'Dexametasona 4 mg/ml ampolla',               N'Dexametasona',            N'Antiinflamatorios', N'Vita',      4.50,   7.00, 1),
-- Antibióticos
 (N'MED-019', N'Amoxicilina 500 mg x 10 cápsulas',           N'Amoxicilina',             N'Antibióticos', N'INTI',      8.00,  12.00, 1),
 (N'MED-020', N'Amoxicilina suspensión 250 mg/5 ml x 60 ml', N'Amoxicilina',             N'Antibióticos', N'Vita',     12.00,  18.00, 1),
 (N'MED-021', N'Amoxicilina + ácido clavulánico 875 mg x 14', N'Amoxicilina + clavulanato', N'Antibióticos', N'Roemmers', 45.00, 65.00, 1),
 (N'MED-022', N'Azitromicina 500 mg x 3 comprimidos',        N'Azitromicina',            N'Antibióticos', N'Genfar',   15.00,  23.00, 1),
 (N'MED-023', N'Ciprofloxacino 500 mg x 10 comprimidos',     N'Ciprofloxacino',          N'Antibióticos', N'MK',       10.00,  15.00, 1),
 (N'MED-024', N'Cefalexina 500 mg x 10 cápsulas',            N'Cefalexina',              N'Antibióticos', N'INTI',     14.00,  21.00, 1),
 (N'MED-025', N'Claritromicina 500 mg x 10 comprimidos',     N'Claritromicina',          N'Antibióticos', N'Abbott',   48.00,  70.00, 1),
 (N'MED-026', N'Cotrimoxazol 800/160 mg x 10 comprimidos',   N'Sulfametoxazol + trimetoprima', N'Antibióticos', N'Cofar', 5.00, 8.00, 1),
 (N'MED-027', N'Doxiciclina 100 mg x 10 cápsulas',           N'Doxiciclina',             N'Antibióticos', N'Genfar',    9.00,  14.00, 1),
 (N'MED-028', N'Metronidazol 500 mg x 10 comprimidos',       N'Metronidazol',            N'Antibióticos', N'Terbol',    5.50,   8.50, 1),
 (N'MED-029', N'Nitrofurantoína 100 mg x 20 cápsulas',       N'Nitrofurantoína',         N'Antibióticos', N'Bagó',     16.00,  24.00, 1),
 (N'MED-030', N'Ceftriaxona 1 g ampolla',                    N'Ceftriaxona',             N'Antibióticos', N'Vita',     12.00,  19.00, 1),
-- Antigripales y respiratorio
 (N'MED-031', N'Antigripal día y noche x 12 comprimidos',    N'Paracetamol + fenilefrina + clorfenamina', N'Antigripales y respiratorio', N'Bagó', 12.00, 18.00, 1),
 (N'MED-032', N'Antigripal sobre polvo limón x 1',           N'Paracetamol + fenilefrina', N'Antigripales y respiratorio', N'INTI', 2.50, 4.00, 1),
 (N'MED-033', N'Jarabe para la tos ambroxol 15 mg/5 ml x 120 ml', N'Ambroxol',           N'Antigripales y respiratorio', N'Vita',  10.00,  15.00, 1),
 (N'MED-034', N'Ambroxol 30 mg x 20 comprimidos',            N'Ambroxol',                N'Antigripales y respiratorio', N'Cofar',  7.00,  11.00, 1),
 (N'MED-035', N'Dextrometorfano jarabe x 120 ml',            N'Dextrometorfano',         N'Antigripales y respiratorio', N'Genfar', 13.00,  19.50, 1),
 (N'MED-036', N'Salbutamol inhalador 100 mcg x 200 dosis',   N'Salbutamol',              N'Antigripales y respiratorio', N'Sanofi', 32.00,  46.00, 1),
 (N'MED-037', N'Pastillas para la garganta miel limón x 16', N'Amilmetacresol',          N'Antigripales y respiratorio', N'Genérico', 9.00, 13.50, 1),
 (N'MED-038', N'Spray nasal oximetazolina 0,05% x 15 ml',    N'Oximetazolina',           N'Antigripales y respiratorio', N'Bayer',  20.00,  29.00, 1),
 (N'MED-039', N'Suero fisiológico nasal x 30 ml',            N'Cloruro de sodio 0,9%',   N'Antigripales y respiratorio', N'INTI',    6.00,   9.00, 1),
 (N'MED-040', N'Vick VapoRub x 50 g',                        N'Mentol + alcanfor + eucalipto', N'Antigripales y respiratorio', N'Genérico', 14.00, 21.00, 1),
 (N'MED-041', N'Montelukast 10 mg x 30 comprimidos',         N'Montelukast',             N'Antigripales y respiratorio', N'MK',     55.00,  80.00, 1),
 (N'MED-042', N'Jarabe de miel y propóleo x 120 ml',         N'Propóleo',                N'Antigripales y respiratorio', N'Vita',   15.00,  22.00, 1),
-- Gastrointestinal
 (N'MED-043', N'Omeprazol 20 mg x 10 cápsulas',              N'Omeprazol',               N'Gastrointestinal', N'INTI',      4.00,   6.50, 1),
 (N'MED-044', N'Omeprazol 40 mg x 14 cápsulas',              N'Omeprazol',               N'Gastrointestinal', N'Genfar',   12.00,  18.00, 1),
 (N'MED-045', N'Ranitidina 150 mg x 10 comprimidos',         N'Ranitidina',              N'Gastrointestinal', N'Cofar',     4.50,   7.00, 1),
 (N'MED-046', N'Sal de fruta sobre x 1',                     N'Bicarbonato + ácido cítrico', N'Gastrointestinal', N'Genérico', 1.50, 2.50, 1),
 (N'MED-047', N'Hidróxido de aluminio y magnesio suspensión x 180 ml', N'Antiácido',     N'Gastrointestinal', N'Vita',     14.00,  21.00, 1),
 (N'MED-048', N'Loperamida 2 mg x 10 comprimidos',           N'Loperamida',              N'Gastrointestinal', N'Bagó',      6.00,   9.00, 1),
 (N'MED-049', N'Sales de rehidratación oral sobre',          N'Sales de rehidratación',  N'Gastrointestinal', N'INTI',      2.00,   3.50, 1),
 (N'MED-050', N'Suero oral 500 ml sabor naranja',            N'Electrolitos',            N'Gastrointestinal', N'Abbott',    9.00,  13.50, 1),
 (N'MED-051', N'Butilescopolamina 10 mg x 10 comprimidos',   N'Butilhioscina',           N'Gastrointestinal', N'Sanofi',   11.00,  16.50, 1),
 (N'MED-052', N'Metoclopramida 10 mg x 10 comprimidos',      N'Metoclopramida',          N'Gastrointestinal', N'Terbol',    4.00,   6.50, 1),
 (N'MED-053', N'Simeticona gotas 40 mg/ml x 15 ml',          N'Simeticona',              N'Gastrointestinal', N'Genfar',   13.00,  19.00, 1),
 (N'MED-054', N'Albendazol 400 mg x 1 comprimido',           N'Albendazol',              N'Gastrointestinal', N'INTI',      3.00,   5.00, 1),
-- Vitaminas y suplementos
 (N'MED-055', N'Vitamina C 1 g efervescente x 10',           N'Ácido ascórbico',         N'Vitaminas y suplementos', N'Bayer',   16.00,  24.00, 1),
 (N'MED-056', N'Vitamina C 500 mg masticable x 100',         N'Ácido ascórbico',         N'Vitaminas y suplementos', N'INTI',    25.00,  37.00, 1),
 (N'MED-057', N'Complejo B x 30 comprimidos',                N'Vitaminas del complejo B', N'Vitaminas y suplementos', N'Vita',   18.00,  27.00, 1),
 (N'MED-058', N'Multivitamínico adulto x 30 comprimidos',    N'Multivitamínico',         N'Vitaminas y suplementos', N'Abbott',  60.00,  88.00, 1),
 (N'MED-059', N'Multivitamínico niños jarabe x 120 ml',      N'Multivitamínico',         N'Vitaminas y suplementos', N'Vita',    28.00,  41.00, 1),
 (N'MED-060', N'Sulfato ferroso 300 mg x 30 comprimidos',    N'Sulfato ferroso',         N'Vitaminas y suplementos', N'Cofar',    9.00,  14.00, 1),
 (N'MED-061', N'Ácido fólico 5 mg x 30 comprimidos',         N'Ácido fólico',            N'Vitaminas y suplementos', N'INTI',     7.00,  11.00, 1),
 (N'MED-062', N'Calcio + vitamina D x 30 comprimidos',       N'Carbonato de calcio + D3', N'Vitaminas y suplementos', N'Bayer',  35.00,  52.00, 1),
 (N'MED-063', N'Omega 3 1000 mg x 60 cápsulas',              N'Aceite de pescado',       N'Vitaminas y suplementos', N'Genérico', 45.00, 66.00, 1),
 (N'MED-064', N'Magnesio + zinc x 30 comprimidos',           N'Magnesio + zinc',         N'Vitaminas y suplementos', N'Vita',    30.00,  44.00, 1),
 (N'MED-065', N'Suplemento nutricional Ensure vainilla 400 g', N'Suplemento nutricional', N'Vitaminas y suplementos', N'Abbott', 115.00, 158.00, 1),
 (N'MED-066', N'Zinc 20 mg jarabe x 120 ml',                 N'Sulfato de zinc',         N'Vitaminas y suplementos', N'INTI',    14.00,  21.00, 1),
-- Dermatológicos
 (N'MED-067', N'Clotrimazol crema 1% x 20 g',                N'Clotrimazol',             N'Dermatológicos', N'Bayer',     12.00,  18.00, 1),
 (N'MED-068', N'Betametasona crema 0,05% x 15 g',            N'Betametasona',            N'Dermatológicos', N'Genfar',    10.00,  15.00, 1),
 (N'MED-069', N'Hidrocortisona crema 1% x 20 g',             N'Hidrocortisona',          N'Dermatológicos', N'INTI',       9.00,  13.50, 1),
 (N'MED-070', N'Sulfadiazina de plata crema x 30 g',         N'Sulfadiazina de plata',   N'Dermatológicos', N'Vita',      18.00,  27.00, 1),
 (N'MED-071', N'Pomada de óxido de zinc x 60 g',             N'Óxido de zinc',           N'Dermatológicos', N'Cofar',      8.00,  12.00, 1),
 (N'MED-072', N'Protector solar FPS 50 x 120 ml',            N'Protector solar',         N'Dermatológicos', N'Genérico',  55.00,  80.00, 1),
 (N'MED-073', N'Aciclovir crema 5% x 10 g',                  N'Aciclovir',               N'Dermatológicos', N'MK',        12.00,  18.00, 1),
 (N'MED-074', N'Ketoconazol shampoo 2% x 120 ml',            N'Ketoconazol',             N'Dermatológicos', N'Genfar',    32.00,  47.00, 1),
 (N'MED-075', N'Crema humectante con urea 10% x 100 g',      N'Urea',                    N'Dermatológicos', N'Genérico',  28.00,  41.00, 1),
 (N'MED-076', N'Permetrina loción 5% x 60 ml',               N'Permetrina',              N'Dermatológicos', N'Terbol',    16.00,  24.00, 1),
-- Cardiovascular
 (N'MED-077', N'Losartán 50 mg x 30 comprimidos',            N'Losartán potásico',       N'Cardiovascular', N'INTI',      12.00,  18.00, 1),
 (N'MED-078', N'Enalapril 10 mg x 20 comprimidos',           N'Enalapril',               N'Cardiovascular', N'Cofar',      6.00,   9.00, 1),
 (N'MED-079', N'Amlodipino 5 mg x 30 comprimidos',           N'Amlodipino',              N'Cardiovascular', N'Genfar',    10.00,  15.00, 1),
 (N'MED-080', N'Atenolol 50 mg x 30 comprimidos',            N'Atenolol',                N'Cardiovascular', N'MK',         8.00,  12.00, 1),
 (N'MED-081', N'Atorvastatina 20 mg x 30 comprimidos',       N'Atorvastatina',           N'Cardiovascular', N'Pfizer',    42.00,  62.00, 1),
 (N'MED-082', N'Simvastatina 20 mg x 30 comprimidos',        N'Simvastatina',            N'Cardiovascular', N'INTI',      14.00,  21.00, 1),
 (N'MED-083', N'Hidroclorotiazida 25 mg x 20 comprimidos',   N'Hidroclorotiazida',       N'Cardiovascular', N'Terbol',     5.00,   8.00, 1),
 (N'MED-084', N'Clopidogrel 75 mg x 30 comprimidos',         N'Clopidogrel',             N'Cardiovascular', N'Sanofi',    70.00, 102.00, 1),
-- Diabetes
 (N'MED-085', N'Metformina 850 mg x 30 comprimidos',         N'Metformina',              N'Diabetes', N'INTI',      9.00,  14.00, 1),
 (N'MED-086', N'Glibenclamida 5 mg x 30 comprimidos',        N'Glibenclamida',           N'Diabetes', N'Cofar',     6.00,   9.50, 1),
 (N'MED-087', N'Insulina NPH 100 UI/ml frasco 10 ml',        N'Insulina humana NPH',     N'Diabetes', N'Sanofi',  110.00, 150.00, 1),
 (N'MED-088', N'Tiras reactivas de glucosa x 50',            N'Tiras reactivas',         N'Diabetes', N'Abbott',  120.00, 165.00, 1),
 (N'MED-089', N'Lancetas estériles x 100',                   N'Lancetas',                N'Diabetes', N'Genérico', 25.00,  37.00, 1),
 (N'MED-090', N'Jeringas para insulina 1 ml x 10',           N'Jeringa de insulina',     N'Diabetes', N'Genérico', 12.00,  18.00, 1),
-- Antialérgicos
 (N'MED-091', N'Loratadina 10 mg x 10 comprimidos',          N'Loratadina',              N'Antialérgicos', N'INTI',      4.00,   6.50, 1),
 (N'MED-092', N'Loratadina jarabe 5 mg/5 ml x 60 ml',        N'Loratadina',              N'Antialérgicos', N'Vita',      10.00,  15.00, 1),
 (N'MED-093', N'Cetirizina 10 mg x 10 comprimidos',          N'Cetirizina',              N'Antialérgicos', N'Genfar',     6.00,   9.00, 1),
 (N'MED-094', N'Clorfenamina 4 mg x 20 comprimidos',         N'Clorfenamina maleato',    N'Antialérgicos', N'Cofar',      3.00,   5.00, 1),
 (N'MED-095', N'Desloratadina 5 mg x 10 comprimidos',        N'Desloratadina',           N'Antialérgicos', N'MK',        18.00,  27.00, 1),
 (N'MED-096', N'Fexofenadina 120 mg x 10 comprimidos',       N'Fexofenadina',            N'Antialérgicos', N'Sanofi',    32.00,  47.00, 1),
-- Oftálmicos y óticos
 (N'MED-097', N'Lágrimas artificiales x 15 ml',              N'Hipromelosa',             N'Oftálmicos y óticos', N'Genfar', 18.00, 27.00, 1),
 (N'MED-098', N'Tobramicina gotas oftálmicas x 5 ml',        N'Tobramicina',             N'Oftálmicos y óticos', N'MK',     22.00, 33.00, 1),
 (N'MED-099', N'Nafazolina gotas oftálmicas x 15 ml',        N'Nafazolina',              N'Oftálmicos y óticos', N'INTI',   12.00, 18.00, 1),
 (N'MED-100', N'Gotas óticas ciprofloxacino + hidrocortisona x 10 ml', N'Ciprofloxacino + hidrocortisona', N'Oftálmicos y óticos', N'Roemmers', 30.00, 44.00, 1),
 (N'MED-101', N'Solución para lentes de contacto x 360 ml',  N'Solución multipropósito', N'Oftálmicos y óticos', N'Genérico', 38.00, 55.00, 1),
-- Cuidado personal e higiene
 (N'HIG-001', N'Pasta dental Colgate Triple Acción x 90 g',  NULL, N'Cuidado personal e higiene', N'Colgate',            7.00,  10.50, 1),
 (N'HIG-002', N'Cepillo dental adulto medio',                NULL, N'Cuidado personal e higiene', N'Colgate',            5.00,   8.00, 0),
 (N'HIG-003', N'Enjuague bucal x 250 ml',                    NULL, N'Cuidado personal e higiene', N'Colgate',           16.00,  24.00, 1),
 (N'HIG-004', N'Jabón antibacterial x 3 unidades',           NULL, N'Cuidado personal e higiene', N'Genérico',          10.00,  15.00, 1),
 (N'HIG-005', N'Alcohol en gel 70% x 250 ml',                NULL, N'Cuidado personal e higiene', N'Genérico',           9.00,  14.00, 1),
 (N'HIG-006', N'Toallas higiénicas x 10',                    NULL, N'Cuidado personal e higiene', N'Johnson & Johnson',  8.00,  12.00, 0),
 (N'HIG-007', N'Desodorante roll-on x 50 ml',                NULL, N'Cuidado personal e higiene', N'Genérico',          14.00,  21.00, 1),
 (N'HIG-008', N'Shampoo anticaspa x 400 ml',                 NULL, N'Cuidado personal e higiene', N'Genérico',          22.00,  33.00, 1),
 (N'HIG-009', N'Preservativos x 3 unidades',                 NULL, N'Cuidado personal e higiene', N'Genérico',           8.00,  12.00, 1),
 (N'HIG-010', N'Mascarillas descartables x 50',              NULL, N'Cuidado personal e higiene', N'3M',                18.00,  27.00, 0),
-- Material de curación
 (N'CUR-001', N'Alcohol medicinal 70% x 1000 ml',            NULL, N'Material de curación', N'Genérico',           14.00,  21.00, 1),
 (N'CUR-002', N'Agua oxigenada 10 vol x 120 ml',             NULL, N'Material de curación', N'Genérico',            4.00,   6.50, 1),
 (N'CUR-003', N'Yodopovidona solución 10% x 120 ml',         NULL, N'Material de curación', N'INTI',               12.00,  18.00, 1),
 (N'CUR-004', N'Gasas estériles 10 x 10 cm x 10 sobres',     NULL, N'Material de curación', N'Genérico',            8.00,  12.00, 1),
 (N'CUR-005', N'Algodón hidrófilo x 100 g',                  NULL, N'Material de curación', N'Genérico',            6.00,   9.00, 0),
 (N'CUR-006', N'Venda elástica 10 cm x 4,5 m',               NULL, N'Material de curación', N'3M',                  9.00,  14.00, 0),
 (N'CUR-007', N'Esparadrapo 2,5 cm x 5 m',                   NULL, N'Material de curación', N'3M',                  5.00,   8.00, 0),
 (N'CUR-008', N'Curitas x 20 unidades',                      NULL, N'Material de curación', N'Johnson & Johnson',   7.00,  10.50, 0),
 (N'CUR-009', N'Jeringa descartable 5 ml con aguja',         NULL, N'Material de curación', N'Genérico',            1.00,   2.00, 1),
 (N'CUR-010', N'Guantes de látex x 100 unidades',            NULL, N'Material de curación', N'Genérico',           45.00,  65.00, 1),
-- Bebé y maternidad
 (N'BEB-001', N'Pañales Huggies talla M x 30',               NULL, N'Bebé y maternidad', N'Huggies',           62.00,  85.00, 0),
 (N'BEB-002', N'Pañales Huggies talla G x 30',               NULL, N'Bebé y maternidad', N'Huggies',           68.00,  92.00, 0),
 (N'BEB-003', N'Toallitas húmedas x 80',                     NULL, N'Bebé y maternidad', N'Huggies',           14.00,  21.00, 1),
 (N'BEB-004', N'Leche de fórmula etapa 1 x 400 g',           NULL, N'Bebé y maternidad', N'Nestlé',            95.00, 130.00, 1),
 (N'BEB-005', N'Leche de fórmula etapa 2 x 400 g',           NULL, N'Bebé y maternidad', N'Nestlé',            92.00, 126.00, 1),
 (N'BEB-006', N'Cereal infantil de arroz x 200 g',           NULL, N'Bebé y maternidad', N'Nestlé',            22.00,  32.00, 1),
 (N'BEB-007', N'Crema para rozaduras x 60 g',                NULL, N'Bebé y maternidad', N'Johnson & Johnson', 20.00,  30.00, 1),
 (N'BEB-008', N'Biberón 250 ml',                             NULL, N'Bebé y maternidad', N'Genérico',          25.00,  38.00, 0),
 (N'BEB-009', N'Prueba de embarazo en tira',                 NULL, N'Bebé y maternidad', N'Genérico',          10.00,  18.00, 1),
-- Equipos y accesorios
 (N'EQU-001', N'Termómetro digital',                         NULL, N'Equipos y accesorios', N'Omron',            28.00,  45.00, 0),
 (N'EQU-002', N'Tensiómetro digital de brazo',               NULL, N'Equipos y accesorios', N'Omron',           220.00, 320.00, 0),
 (N'EQU-003', N'Glucómetro con 10 tiras',                    NULL, N'Equipos y accesorios', N'Abbott',          140.00, 210.00, 0),
 (N'EQU-004', N'Nebulizador de compresor',                   NULL, N'Equipos y accesorios', N'Omron',           260.00, 380.00, 0),
 (N'EQU-005', N'Oxímetro de pulso de dedo',                  NULL, N'Equipos y accesorios', N'Genérico',         60.00,  95.00, 0),
 (N'EQU-006', N'Bolsa de agua caliente 2 litros',            NULL, N'Equipos y accesorios', N'Genérico',         22.00,  35.00, 0),
 (N'EQU-007', N'Pastillero semanal',                         NULL, N'Equipos y accesorios', N'Genérico',          8.00,  15.00, 0),
 (N'EQU-008', N'Faja lumbar talla única',                    NULL, N'Equipos y accesorios', N'Genérico',         70.00, 110.00, 0);

INSERT INTO dbo.Productos
    (IdCategoria, IdMarca, Codigo, CodigoBarras, Nombre, NombreGenerico, Descripcion,
     PrecioCompra, PrecioVenta, Peso, ControlaInventario, ManejaLotes, TieneVencimiento, PermiteVenta,
     Estado, FechaRegistro)
SELECT c.Id, m.Id, p.Codigo,
       N'7771234' + RIGHT(N'000000' + CAST(ROW_NUMBER() OVER (ORDER BY p.Codigo) AS nvarchar(6)), 6),
       p.Nombre, p.Generico, p.Nombre,
       p.PrecioCompra, p.PrecioVenta, NULL, 1, 1, p.Vence, 1,
       0, @RegCatalogo
FROM   @P p
JOIN   dbo.Categorias c ON c.Nombre = p.Categoria
JOIN   dbo.Marcas     m ON m.Nombre = p.Marca;

IF (SELECT COUNT(*) FROM dbo.Productos) <> (SELECT COUNT(*) FROM @P)
    THROW 50003, N'Algún producto no encontró su categoría o marca. Revisa los nombres en la lista @P.', 1;

IF OBJECT_ID('tempdb..#Prod') IS NOT NULL DROP TABLE #Prod;
SELECT Id AS IdProducto, PrecioCompra, PrecioVenta, TieneVencimiento
INTO   #Prod
FROM   dbo.Productos;

/* =====================================================================
   6. CLIENTES (200; edad 14+, celular de 8 dígitos)
   ===================================================================== */

IF OBJECT_ID('tempdb..#Num') IS NOT NULL DROP TABLE #Num;
SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS k
INTO   #Num
FROM   sys.all_objects a CROSS JOIN sys.all_objects b;

DECLARE @Nom TABLE (i int IDENTITY(1,1), Nombre nvarchar(60));
INSERT INTO @Nom (Nombre) VALUES
 (N'Juan'),(N'Carlos'),(N'Luis'),(N'Jorge'),(N'Miguel'),(N'José'),(N'Mario'),(N'Fernando'),(N'Roberto'),(N'Diego'),
 (N'Andrés'),(N'Ricardo'),(N'Marcelo'),(N'Gonzalo'),(N'Rodrigo'),(N'Álvaro'),(N'Daniel'),(N'Sergio'),(N'Wilson'),(N'Freddy'),
 (N'María'),(N'Ana'),(N'Carmen'),(N'Rosa'),(N'Patricia'),(N'Lucía'),(N'Sandra'),(N'Gabriela'),(N'Verónica'),(N'Claudia'),
 (N'Silvia'),(N'Jimena'),(N'Paola'),(N'Daniela'),(N'Mariela'),(N'Fabiola'),(N'Ximena'),(N'Valeria'),(N'Lourdes'),(N'Wendy');

DECLARE @Ape TABLE (i int IDENTITY(1,1), Apellido nvarchar(60));
INSERT INTO @Ape (Apellido) VALUES
 (N'Mamani'),(N'Quispe'),(N'Choque'),(N'Flores'),(N'Condori'),(N'Gutiérrez'),(N'Rojas'),(N'Vargas'),(N'Fernández'),(N'López'),
 (N'Pérez'),(N'García'),(N'Rodríguez'),(N'Morales'),(N'Torrez'),(N'Gonzales'),(N'Mendoza'),(N'Rocha'),(N'Salazar'),(N'Vásquez'),
 (N'Herrera'),(N'Castro'),(N'Ortiz'),(N'Aguilar'),(N'Cruz'),(N'Limachi'),(N'Apaza'),(N'Ticona'),(N'Huanca'),(N'Villca');

DECLARE @Calle TABLE (i int IDENTITY(1,1), Calle nvarchar(80));
INSERT INTO @Calle (Calle) VALUES
 (N'Av. América'),(N'Av. Blanco Galindo'),(N'Calle Sucre'),(N'Calle Bolívar'),(N'Av. Heroínas'),(N'Calle Jordán'),
 (N'Av. Ayacucho'),(N'Calle España'),(N'Av. Libertador'),(N'Calle Junín'),(N'Av. Petrolera'),(N'Calle Antezana');

IF OBJECT_ID('tempdb..#Cli') IS NOT NULL DROP TABLE #Cli;
SELECT k,
       1 + ABS(CHECKSUM(NEWID())) % 40 AS rN,
       1 + ABS(CHECKSUM(NEWID())) % 30 AS rA1,
       1 + ABS(CHECKSUM(NEWID())) % 30 AS rA2,
       1 + ABS(CHECKSUM(NEWID())) % 12 AS rC,
       ABS(CHECKSUM(NEWID())) % 100     AS r1,
       ABS(CHECKSUM(NEWID())) % 100     AS r2,
       ABS(CHECKSUM(NEWID())) % 9000    AS r3
INTO   #Cli
FROM   #Num WHERE k <= 200;

INSERT INTO dbo.Clientes (Nombres, Apellidos, NitCi, Telefono, Correo, Direccion, FechaNacimiento, Observacion, Estado, FechaRegistro)
SELECT n.Nombre,
       a1.Apellido + N' ' + a2.Apellido,
       CAST(3100000 + c.k * 24571 AS nvarchar(20)),                                   -- CI único de 7 dígitos
       CASE WHEN c.r1 % 2 = 0 THEN N'7' ELSE N'6' END
         + RIGHT(N'0000000' + CAST((c.k * 48271 + c.r3) % 10000000 AS nvarchar(7)), 7), -- celular 8 dígitos
       CASE WHEN c.r2 < 45 THEN N'cliente' + CAST(c.k AS nvarchar(10)) + N'@gmail.com' END,
       CASE WHEN c.r2 < 80 THEN ca.Calle + N' N° ' + CAST(100 + c.r3 % 1900 AS nvarchar(10)) END,
       CASE WHEN c.r1 < 70 THEN DATEADD(DAY, -(c.r3 % 365), DATEADD(YEAR, -(15 + c.r1 % 60), @Hoy)) END, -- 15 a 75 años
       CASE WHEN c.r2 > 95 THEN N'Cliente frecuente' END,
       0,
       DATEADD(DAY, -(c.r3 % 60), CAST(@Inicio AS datetime))
FROM   #Cli c
JOIN   @Nom   n  ON n.i  = c.rN
JOIN   @Ape   a1 ON a1.i = c.rA1
JOIN   @Ape   a2 ON a2.i = c.rA2
JOIN   @Calle ca ON ca.i = c.rC;

IF OBJECT_ID('tempdb..#ClienteIds') IS NOT NULL DROP TABLE #ClienteIds;
SELECT ROW_NUMBER() OVER (ORDER BY Id) AS i, Id AS IdCliente INTO #ClienteIds FROM dbo.Clientes;
DECLARE @NClientes int = (SELECT COUNT(*) FROM #ClienteIds);

IF OBJECT_ID('tempdb..#ProvIds') IS NOT NULL DROP TABLE #ProvIds;
SELECT ROW_NUMBER() OVER (ORDER BY Id) AS i, Id AS IdProveedor INTO #ProvIds FROM dbo.Proveedores;
DECLARE @NProv int = (SELECT COUNT(*) FROM #ProvIds);

/* =====================================================================
   7. DÍAS HÁBILES (lunes a sábado)
   1900-01-01 fue lunes, así que (días % 7) = 6 es domingo.
   ===================================================================== */

IF OBJECT_ID('tempdb..#Dias') IS NOT NULL DROP TABLE #Dias;
SELECT DATEADD(DAY, k - 1, @Inicio) AS Fecha
INTO   #Dias
FROM   #Num
WHERE  DATEADD(DAY, k - 1, @Inicio) <= @Hoy
  AND  DATEDIFF(DAY, '19000101', DATEADD(DAY, k - 1, @Inicio)) % 7 <> 6;

IF OBJECT_ID('tempdb..#DiasVenta') IS NOT NULL DROP TABLE #DiasVenta;
SELECT ROW_NUMBER() OVER (ORDER BY Fecha) AS i, Fecha
INTO   #DiasVenta
FROM   #Dias
WHERE  Fecha > @Inicio;            -- el primer día solo se carga el inventario inicial
DECLARE @NDiasVenta int = (SELECT COUNT(*) FROM #DiasVenta);

/* =====================================================================
   8. PLAN DE COMPRAS Y LOTES (en tablas temporales)
   ===================================================================== */

IF OBJECT_ID('tempdb..#CompraTmp') IS NOT NULL DROP TABLE #CompraTmp;
CREATE TABLE #CompraTmp (
    Tmp int IDENTITY(1,1) PRIMARY KEY,
    n int, IdSucursal int, IdUsuario int, IdProveedor int,
    Fecha datetime, Inicial bit, NumItems int,
    TipoDocumento nvarchar(30), IdCompra int NULL);

-- Compra de apertura: todo el catálogo en cada sucursal.
INSERT INTO #CompraTmp (n, IdSucursal, IdUsuario, IdProveedor, Fecha, Inicial, NumItems, TipoDocumento)
SELECT s.n, s.IdSucursal, s.IdUsuario, p.IdProveedor,
       DATEADD(HOUR, 9, CAST(@Inicio AS datetime)), 1, 0, N'Factura'
FROM   #Suc s
JOIN   #ProvIds p ON p.i = s.n;

-- Reposición cada 14 días por sucursal (domingo pasa a lunes).
INSERT INTO #CompraTmp (n, IdSucursal, IdUsuario, IdProveedor, Fecha, Inicial, NumItems, TipoDocumento)
SELECT s.n, s.IdSucursal, s.IdUsuario,
       pr.IdProveedor,
       DATEADD(MINUTE, 600 + r.r % 300,
           CAST(CASE WHEN DATEDIFF(DAY, '19000101', DATEADD(DAY, 14 * x.k + s.n, @Inicio)) % 7 = 6
                     THEN DATEADD(DAY, 14 * x.k + s.n + 1, @Inicio)
                     ELSE DATEADD(DAY, 14 * x.k + s.n, @Inicio) END AS datetime)),
       0,
       12 + r.r % 14,
       CASE WHEN r.r % 10 = 0 THEN N'Nota de venta' ELSE N'Factura' END
FROM   #Suc s
CROSS  JOIN (SELECT k FROM #Num WHERE k <= 14) x
CROSS  APPLY (SELECT ABS(CHECKSUM(NEWID(), s.n, x.k)) AS r) r
JOIN   #ProvIds pr ON pr.i = 1 + r.r % @NProv
WHERE  DATEADD(DAY, 14 * x.k + s.n + 1, @Inicio) < @Hoy;

IF OBJECT_ID('tempdb..#LoteTmp') IS NOT NULL DROP TABLE #LoteTmp;
CREATE TABLE #LoteTmp (
    Tmp int IDENTITY(1,1) PRIMARY KEY,
    CompraTmp int, IdSucursal int, IdProducto int, FechaCompra datetime,
    Inicial bit, Cantidad decimal(18,3), Costo decimal(18,2), PrecioVenta decimal(18,2),
    TieneVencimiento bit, FechaFabricacion date NULL, FechaVencimiento date NULL,
    NumeroLote nvarchar(100) NULL, Vendido decimal(18,3) NOT NULL DEFAULT 0, IdLote int NULL);

-- Lotes de la compra de apertura
INSERT INTO #LoteTmp (CompraTmp, IdSucursal, IdProducto, FechaCompra, Inicial, Costo, PrecioVenta, TieneVencimiento)
SELECT c.Tmp, c.IdSucursal, p.IdProducto, c.Fecha, 1, p.PrecioCompra, p.PrecioVenta, p.TieneVencimiento
FROM   #CompraTmp c
CROSS  JOIN #Prod p
WHERE  c.Inicial = 1;

-- Lotes de reposición: productos al azar en cada compra
INSERT INTO #LoteTmp (CompraTmp, IdSucursal, IdProducto, FechaCompra, Inicial, Costo, PrecioVenta, TieneVencimiento)
SELECT c.Tmp, c.IdSucursal, p.IdProducto, c.Fecha, 0, p.PrecioCompra, p.PrecioVenta, p.TieneVencimiento
FROM   #CompraTmp c
CROSS  APPLY (SELECT TOP (c.NumItems) pp.*
              FROM   #Prod pp
              ORDER  BY CHECKSUM(NEWID(), c.Tmp)) p
WHERE  c.Inicial = 0;

-- Cantidades según precio (lo barato se compra en más cantidad)
UPDATE #LoteTmp
SET Cantidad = (CASE WHEN PrecioVenta >= 150 THEN 8  + ABS(CHECKSUM(NEWID())) % 10
                     WHEN PrecioVenta >= 50  THEN 20 + ABS(CHECKSUM(NEWID())) % 30
                     WHEN PrecioVenta >= 15  THEN 50 + ABS(CHECKSUM(NEWID())) % 80
                     ELSE                         90 + ABS(CHECKSUM(NEWID())) % 180 END)
               * CASE WHEN Inicial = 1 THEN 1.0 ELSE 0.6 END;

UPDATE #LoteTmp SET Cantidad = ROUND(Cantidad, 0);

-- Vencimientos: normal = 8 a 30 meses después de la compra
UPDATE #LoteTmp
SET FechaVencimiento = CASE WHEN TieneVencimiento = 1
                            THEN DATEADD(DAY, ABS(CHECKSUM(NEWID())) % 28,
                                 DATEADD(MONTH, 8 + ABS(CHECKSUM(NEWID())) % 23, CAST(FechaCompra AS date)))
                       END;

-- Casos para la vista de vencimientos: ~12% de lotes de reposición
-- (comprados hace más de 60 días) vencen entre hace 25 días y dentro de 60.
UPDATE #LoteTmp
SET FechaVencimiento = DATEADD(DAY, -25 + ABS(CHECKSUM(NEWID())) % 86, @Hoy)
WHERE  TieneVencimiento = 1
  AND  Inicial = 0
  AND  FechaCompra < DATEADD(DAY, -60, @Hoy)
  AND  ABS(CHECKSUM(NEWID())) % 100 < 12;

-- Fabricación: 2 a 11 meses antes de la compra
UPDATE #LoteTmp
SET FechaFabricacion = DATEADD(MONTH, -(2 + ABS(CHECKSUM(NEWID())) % 10), CAST(FechaCompra AS date)),
    NumeroLote = N'L' + FORMAT(FechaCompra, 'yyMMdd') + N'-' + RIGHT(N'0000' + CAST(Tmp AS nvarchar(10)), 4);

/* =====================================================================
   9. PLAN DE VENTAS (~1000)
   ===================================================================== */

IF OBJECT_ID('tempdb..#VentaTmp') IS NOT NULL DROP TABLE #VentaTmp;
CREATE TABLE #VentaTmp (
    Tmp int IDENTITY(1,1) PRIMARY KEY,
    IdSucursal int, IdUsuario int, IdCliente int NULL, Fecha datetime,
    Acredito bit, NumItems int, MetodoPago nvarchar(20),
    Total decimal(18,2) NULL, PagoInicial decimal(18,2) NULL, Abono decimal(18,2) NULL,
    FechaAbono datetime NULL, MontoPagado decimal(18,2) NULL, SaldoPendiente decimal(18,2) NULL,
    FechaLimitePago date NULL, IdVenta int NULL);

;WITH base AS (
    SELECT k,
           ABS(CHECKSUM(NEWID())) % 100      AS rSuc,
           1 + ABS(CHECKSUM(NEWID())) % @NDiasVenta AS rDia,
           ABS(CHECKSUM(NEWID())) % 660      AS rMin,    -- 08:30 a 19:30
           ABS(CHECKSUM(NEWID())) % 100      AS rCli,
           1 + ABS(CHECKSUM(NEWID())) % @NClientes AS rCliId,
           ABS(CHECKSUM(NEWID())) % 100      AS rCred,
           ABS(CHECKSUM(NEWID())) % 100      AS rItems,
           ABS(CHECKSUM(NEWID())) % 100      AS rPago
    FROM   #Num
    WHERE  k <= @CantidadVentas + 80
)
INSERT INTO #VentaTmp (IdSucursal, IdUsuario, IdCliente, Fecha, Acredito, NumItems, MetodoPago)
SELECT s.IdSucursal, s.IdUsuario,
       CASE WHEN b.rCli < 55 THEN c.IdCliente END,
       DATEADD(MINUTE, 510 + b.rMin, CAST(d.Fecha AS datetime)),
       CASE WHEN b.rCli < 55 AND b.rCred < 12 THEN 1 ELSE 0 END,
       CASE WHEN b.rItems < 45 THEN 1 WHEN b.rItems < 75 THEN 2 WHEN b.rItems < 92 THEN 3 ELSE 4 END,
       CASE WHEN b.rPago < 70 THEN N'EFECTIVO' ELSE N'QR' END
FROM   base b
JOIN   #Suc s        ON s.n = CASE WHEN b.rSuc < 40 THEN 1 WHEN b.rSuc < 75 THEN 2 ELSE 3 END
JOIN   #DiasVenta d  ON d.i = b.rDia
JOIN   #ClienteIds c ON c.i = b.rCliId;

-- Nada en el futuro y exactamente @CantidadVentas (o menos si es muy temprano hoy)
DELETE FROM #VentaTmp WHERE Fecha > @Ahora;
DELETE v FROM #VentaTmp v
WHERE  v.Tmp NOT IN (SELECT TOP (@CantidadVentas) Tmp FROM #VentaTmp ORDER BY Tmp);

-- Detalle: productos con lote válido en la sucursal a la fecha de la venta
IF OBJECT_ID('tempdb..#DetTmp') IS NOT NULL DROP TABLE #DetTmp;
CREATE TABLE #DetTmp (
    VentaTmp int, Linea int, IdProducto int, LoteTmp int NULL,
    Cantidad decimal(18,3), PrecioVenta decimal(18,2), SubTotal decimal(18,2));

INSERT INTO #DetTmp (VentaTmp, Linea, IdProducto)
SELECT v.Tmp, x.k, l.IdProducto
FROM   #VentaTmp v
JOIN   #Num x ON x.k <= v.NumItems
CROSS  APPLY (SELECT TOP (1) lt.IdProducto
              FROM   #LoteTmp lt
              WHERE  lt.IdSucursal = v.IdSucursal
                AND  lt.FechaCompra <= v.Fecha
                AND  (lt.FechaVencimiento IS NULL OR lt.FechaVencimiento > CAST(v.Fecha AS date))
              ORDER  BY CHECKSUM(NEWID(), v.Tmp, x.k)) l;

-- Un producto una sola vez por venta
;WITH dup AS (
    SELECT ROW_NUMBER() OVER (PARTITION BY VentaTmp, IdProducto ORDER BY Linea) AS rn FROM #DetTmp)
DELETE FROM dup WHERE rn > 1;

-- Lote FEFO (primero el que vence antes) como hace el sistema
UPDATE d
SET    d.LoteTmp = f.Tmp
FROM   #DetTmp d
JOIN   #VentaTmp v ON v.Tmp = d.VentaTmp
CROSS  APPLY (SELECT TOP (1) lt.Tmp
              FROM   #LoteTmp lt
              WHERE  lt.IdSucursal = v.IdSucursal
                AND  lt.IdProducto = d.IdProducto
                AND  lt.FechaCompra <= v.Fecha
                AND  (lt.FechaVencimiento IS NULL OR lt.FechaVencimiento > CAST(v.Fecha AS date))
              ORDER  BY ISNULL(lt.FechaVencimiento, '99991231'), lt.FechaCompra, lt.Tmp) f;

-- Cantidad y precio
UPDATE d
SET    d.PrecioVenta = p.PrecioVenta,
       d.Cantidad = CASE WHEN p.PrecioVenta >= 100 THEN 1
                         WHEN p.PrecioVenta >= 30  THEN 1 + ABS(CHECKSUM(NEWID())) % 2
                         ELSE 1 + ABS(CHECKSUM(NEWID())) % 4 END
FROM   #DetTmp d
JOIN   #Prod p ON p.IdProducto = d.IdProducto;

UPDATE #DetTmp SET SubTotal = ROUND(Cantidad * PrecioVenta, 2);

-- Vendido por lote; si algún lote quedara negativo se aumenta su compra
UPDATE l
SET    l.Vendido = x.Vendido
FROM   #LoteTmp l
JOIN  (SELECT LoteTmp, SUM(Cantidad) AS Vendido FROM #DetTmp GROUP BY LoteTmp) x ON x.LoteTmp = l.Tmp;

UPDATE #LoteTmp SET Cantidad = Vendido + 10 WHERE Vendido > Cantidad;

-- Totales y pagos de cada venta
UPDATE v
SET    v.Total = x.Total
FROM   #VentaTmp v
JOIN  (SELECT VentaTmp, SUM(SubTotal) AS Total FROM #DetTmp GROUP BY VentaTmp) x ON x.VentaTmp = v.Tmp;

DELETE FROM #VentaTmp WHERE Total IS NULL;   -- por si alguna quedó sin productos

-- Contado: pago completo
UPDATE #VentaTmp
SET    PagoInicial = Total, Abono = 0, MontoPagado = Total, SaldoPendiente = 0, FechaLimitePago = NULL
WHERE  Acredito = 0;

-- Crédito: la mitad deja un pago inicial (30% a 50%); límite a 30 días
UPDATE #VentaTmp
SET    PagoInicial = CASE WHEN ABS(CHECKSUM(NEWID())) % 2 = 0
                          THEN ROUND(Total * (30 + ABS(CHECKSUM(NEWID())) % 21) / 100.0, 0)
                          ELSE 0 END,
       FechaLimitePago = DATEADD(DAY, 30, CAST(Fecha AS date))
WHERE  Acredito = 1;

UPDATE #VentaTmp SET PagoInicial = 0
WHERE  Acredito = 1 AND (PagoInicial <= 0 OR PagoInicial >= Total);

-- Créditos de hace más de 40 días: pagados con un abono 15 a 35 días después
UPDATE #VentaTmp
SET    FechaAbono = DATEADD(MINUTE, ABS(CHECKSUM(NEWID())) % 300,
                    DATEADD(HOUR, 10, CAST(DATEADD(DAY, 15 + ABS(CHECKSUM(NEWID())) % 21, CAST(Fecha AS date)) AS datetime)))
WHERE  Acredito = 1 AND Fecha < DATEADD(DAY, -40, @Hoy);

-- El abono nunca cae en domingo
UPDATE #VentaTmp SET FechaAbono = DATEADD(DAY, 1, FechaAbono)
WHERE  FechaAbono IS NOT NULL AND DATEDIFF(DAY, '19000101', FechaAbono) % 7 = 6;

UPDATE #VentaTmp
SET    Abono = CASE WHEN FechaAbono IS NOT NULL THEN Total - PagoInicial ELSE 0 END
WHERE  Acredito = 1;

UPDATE #VentaTmp
SET    MontoPagado = PagoInicial + Abono,
       SaldoPendiente = Total - PagoInicial - Abono
WHERE  Acredito = 1;

/* =====================================================================
   10. INSERTAR COMPRAS, LOTES Y DETALLE DE COMPRAS
   ===================================================================== */

IF OBJECT_ID('tempdb..#Map') IS NOT NULL DROP TABLE #Map;
CREATE TABLE #Map (Tmp int, Id int);

MERGE dbo.Compras AS t
USING (SELECT c.*, x.Total
       FROM   #CompraTmp c
       JOIN  (SELECT CompraTmp, SUM(ROUND(Cantidad * Costo, 2)) AS Total FROM #LoteTmp GROUP BY CompraTmp) x
              ON x.CompraTmp = c.Tmp) AS s
ON 1 = 0
WHEN NOT MATCHED THEN
    INSERT (IdSucursal, IdProveedor, IdUsuario, TipoDocumento, NumeroDocumento, FechaCompra,
            SubTotal, Descuento, Impuesto, Total, Observacion, EstadoCompra, Estado, FechaRegistro)
    VALUES (s.IdSucursal, s.IdProveedor, s.IdUsuario, s.TipoDocumento,
            CASE WHEN s.TipoDocumento = N'Factura' THEN N'FAC-' ELSE N'NV-' END
              + RIGHT(N'000000' + CAST(1000 + s.Tmp AS nvarchar(10)), 6),
            s.Fecha, s.Total, 0, 0, s.Total,
            CASE WHEN s.Inicial = 1 THEN N'Inventario inicial de apertura' END,
            N'REGISTRADA', 0, s.Fecha)
OUTPUT s.Tmp, inserted.Id INTO #Map (Tmp, Id);

UPDATE c SET c.IdCompra = m.Id FROM #CompraTmp c JOIN #Map m ON m.Tmp = c.Tmp;
TRUNCATE TABLE #Map;

MERGE dbo.Lotes AS t
USING #LoteTmp AS s
ON 1 = 0
WHEN NOT MATCHED THEN
    INSERT (IdSucursal, IdProducto, NumeroLote, FechaFabricacion, FechaVencimiento,
            CantidadInicial, CantidadDisponible, CostoCompra, Estado, FechaRegistro)
    VALUES (s.IdSucursal, s.IdProducto, s.NumeroLote, s.FechaFabricacion, s.FechaVencimiento,
            s.Cantidad, s.Cantidad - s.Vendido, s.Costo, 0, s.FechaCompra)
OUTPUT s.Tmp, inserted.Id INTO #Map (Tmp, Id);

UPDATE l SET l.IdLote = m.Id FROM #LoteTmp l JOIN #Map m ON m.Tmp = l.Tmp;
TRUNCATE TABLE #Map;

INSERT INTO dbo.DetalleCompras (IdCompra, IdProducto, IdLote, Cantidad, PrecioCompra, Descuento, Impuesto, SubTotal, Estado, FechaRegistro)
SELECT c.IdCompra, l.IdProducto, l.IdLote, l.Cantidad, l.Costo, 0, 0, ROUND(l.Cantidad * l.Costo, 2), 0, l.FechaCompra
FROM   #LoteTmp l
JOIN   #CompraTmp c ON c.Tmp = l.CompraTmp;

/* =====================================================================
   11. CAJAS (una por sucursal y día hábil; la de hoy queda ABIERTA)
   ===================================================================== */

INSERT INTO dbo.Caja (IdSucursal, IdUsuarioApertura, IdUsuarioCierre, FechaApertura, FechaCierre,
                      MontoInicial, MontoFinal, EstadoCaja, Observacion, Estado, FechaRegistro)
SELECT s.IdSucursal, s.IdUsuario,
       CASE WHEN d.Fecha < @Hoy THEN s.IdUsuario END,
       DATEADD(MINUTE, 480, CAST(d.Fecha AS datetime)),
       CASE WHEN d.Fecha < @Hoy THEN DATEADD(MINUTE, 1200, CAST(d.Fecha AS datetime)) END,
       CASE s.n WHEN 1 THEN 300 WHEN 2 THEN 250 ELSE 200 END,
       NULL,
       CASE WHEN d.Fecha < @Hoy THEN N'CERRADA' ELSE N'ABIERTA' END,
       NULL, 0,
       DATEADD(MINUTE, 480, CAST(d.Fecha AS datetime))
FROM   #Suc s
CROSS  JOIN #Dias d
WHERE  d.Fecha > @Inicio;

IF OBJECT_ID('tempdb..#CajaIds') IS NOT NULL DROP TABLE #CajaIds;
SELECT Id AS IdCaja, IdSucursal, CAST(FechaApertura AS date) AS Fecha
INTO   #CajaIds
FROM   dbo.Caja;

/* =====================================================================
   12. INSERTAR VENTAS, DETALLE Y PAGOS
   ===================================================================== */

MERGE dbo.Ventas AS t
USING #VentaTmp AS s
ON 1 = 0
WHEN NOT MATCHED THEN
    INSERT (IdSucursal, IdCliente, IdUsuario, ACredito, MontoPagado, SaldoPendiente, FechaLimitePago,
            FechaVenta, Total, Observacion, EstadoVenta, Estado, FechaRegistro)
    VALUES (s.IdSucursal, s.IdCliente, s.IdUsuario, s.Acredito, s.MontoPagado, s.SaldoPendiente, s.FechaLimitePago,
            s.Fecha, s.Total, NULL, N'COMPLETADA', 0, s.Fecha)
OUTPUT s.Tmp, inserted.Id INTO #Map (Tmp, Id);

UPDATE v SET v.IdVenta = m.Id FROM #VentaTmp v JOIN #Map m ON m.Tmp = v.Tmp;
TRUNCATE TABLE #Map;

INSERT INTO dbo.DetalleVentas (IdVenta, IdProducto, IdLote, Cantidad, PrecioVenta, Descuento, Impuesto, SubTotal, Estado, FechaRegistro)
SELECT v.IdVenta, d.IdProducto, l.IdLote, d.Cantidad, d.PrecioVenta, 0, 0, d.SubTotal, 0, v.Fecha
FROM   #DetTmp d
JOIN   #VentaTmp v ON v.Tmp = d.VentaTmp
JOIN   #LoteTmp  l ON l.Tmp = d.LoteTmp;

-- Pago al momento de la venta (contado o pago inicial del crédito)
INSERT INTO dbo.Pagos (IdVenta, IdCaja, MetodoPago, Monto, Referencia, Observacion, Estado, FechaRegistro)
SELECT v.IdVenta, c.IdCaja, v.MetodoPago, v.PagoInicial,
       CASE WHEN v.MetodoPago = N'QR' THEN N'QR-' + RIGHT(N'00000000' + CAST(ABS(CHECKSUM(NEWID())) % 100000000 AS nvarchar(8)), 8) END,
       CASE WHEN v.Acredito = 1 THEN N'Pago inicial del crédito' END,
       0, v.Fecha
FROM   #VentaTmp v
JOIN   #CajaIds  c ON c.IdSucursal = v.IdSucursal AND c.Fecha = CAST(v.Fecha AS date)
WHERE  v.PagoInicial > 0;

-- Abonos de créditos antiguos
INSERT INTO dbo.Pagos (IdVenta, IdCaja, MetodoPago, Monto, Referencia, Observacion, Estado, FechaRegistro)
SELECT v.IdVenta, c.IdCaja,
       CASE WHEN ABS(CHECKSUM(NEWID())) % 100 < 65 THEN N'EFECTIVO' ELSE N'QR' END,
       v.Abono, NULL, N'Abono a crédito', 0, v.FechaAbono
FROM   #VentaTmp v
JOIN   #CajaIds  c ON c.IdSucursal = v.IdSucursal AND c.Fecha = CAST(v.FechaAbono AS date)
WHERE  v.Abono > 0;

/* =====================================================================
   13. GASTOS
   ===================================================================== */

DECLARE @Concepto TABLE (i int IDENTITY(1,1), Concepto nvarchar(250), Minimo int, Rango int);
INSERT INTO @Concepto (Concepto, Minimo, Rango) VALUES
 (N'Productos de limpieza', 25, 60), (N'Material de escritorio', 15, 50), (N'Movilidad y transporte', 10, 40),
 (N'Refrigerio del personal', 20, 40), (N'Bolsas y empaques', 30, 70), (N'Mantenimiento del local', 50, 150),
 (N'Fotocopias e impresiones', 5, 25), (N'Recarga de gas', 25, 20);

-- Servicios fijos: el primer día hábil de cada mes
INSERT INTO dbo.Gastos (IdCaja, IdUsuario, Concepto, NumeroComprobante, Monto, Observacion, Estado, FechaRegistro)
SELECT c.IdCaja, s.IdUsuario, f.Concepto,
       N'FAC-' + CAST(100000 + ABS(CHECKSUM(NEWID())) % 900000 AS nvarchar(10)),
       f.Minimo + ABS(CHECKSUM(NEWID())) % f.Rango, NULL, 0,
       DATEADD(MINUTE, 660 + ABS(CHECKSUM(NEWID())) % 120, CAST(c.Fecha AS datetime))
FROM   #CajaIds c
JOIN   #Suc s ON s.IdSucursal = c.IdSucursal
CROSS  JOIN (VALUES (N'Pago de energía eléctrica', 180, 170),
                    (N'Pago de agua potable',       60,  60),
                    (N'Servicio de internet',      150, 100)) f(Concepto, Minimo, Rango)
WHERE  c.Fecha = (SELECT MIN(c2.Fecha) FROM #CajaIds c2
                  WHERE c2.IdSucursal = c.IdSucursal
                    AND YEAR(c2.Fecha) = YEAR(c.Fecha) AND MONTH(c2.Fecha) = MONTH(c.Fecha));

-- Gastos menores en ~25% de las cajas
IF OBJECT_ID('tempdb..#GastoTmp') IS NOT NULL DROP TABLE #GastoTmp;
SELECT c.IdCaja, c.IdSucursal, c.Fecha,
       1 + ABS(CHECKSUM(NEWID())) % 8 AS rC,
       ABS(CHECKSUM(NEWID())) % 1000  AS r1
INTO   #GastoTmp
FROM   #CajaIds c
WHERE  ABS(CHECKSUM(NEWID())) % 100 < 25;

INSERT INTO dbo.Gastos (IdCaja, IdUsuario, Concepto, NumeroComprobante, Monto, Observacion, Estado, FechaRegistro)
SELECT g.IdCaja, s.IdUsuario, k.Concepto,
       CASE WHEN g.r1 % 2 = 0 THEN N'REC-' + CAST(1000 + g.r1 AS nvarchar(10)) END,
       k.Minimo + g.r1 % k.Rango, NULL, 0,
       DATEADD(MINUTE, 720 + g.r1 % 300, CAST(g.Fecha AS datetime))
FROM   #GastoTmp g
JOIN   #Suc s ON s.IdSucursal = g.IdSucursal
JOIN   @Concepto k ON k.i = g.rC;

-- Ningún gasto en el futuro (caja de hoy)
DELETE FROM dbo.Gastos WHERE FechaRegistro > @Ahora;

/* =====================================================================
   14. CIERRE DE CAJAS: monto inicial + cobros - gastos
   ===================================================================== */

UPDATE c
SET    c.MontoFinal = c.MontoInicial
                    + ISNULL((SELECT SUM(p.Monto) FROM dbo.Pagos p  WHERE p.IdCaja = c.Id), 0)
                    - ISNULL((SELECT SUM(g.Monto) FROM dbo.Gastos g WHERE g.IdCaja = c.Id), 0)
FROM   dbo.Caja c
WHERE  c.EstadoCaja = N'CERRADA';

/* =====================================================================
   15. INVENTARIO POR SUCURSAL (stock = suma de lotes)
   ===================================================================== */

INSERT INTO dbo.InventarioSucursal (IdSucursal, IdProducto, StockActual, StockMinimo, StockMaximo, PuntoReorden, Ubicacion, Estado, FechaRegistro)
SELECT x.IdSucursal, x.IdProducto, x.Stock,
       x.Minimo,
       x.Minimo * 6,
       CEILING(x.Minimo * 1.5),
       N'Estante ' + CHAR(65 + x.r % 8) + N'-' + CAST(1 + x.r % 6 AS nvarchar(2)),
       0, CAST(@Inicio AS datetime)
FROM (
    SELECT l.IdSucursal, l.IdProducto,
           SUM(l.Cantidad - l.Vendido) AS Stock,
           CASE WHEN MAX(l.PrecioVenta) >= 100 THEN 3
                WHEN MAX(l.PrecioVenta) >= 30  THEN 8
                ELSE 20 END AS Minimo,
           ABS(CHECKSUM(NEWID())) % 1000 AS r
    FROM   #LoteTmp l
    GROUP  BY l.IdSucursal, l.IdProducto
) x;

-- ~6% de productos con stock bajo el mínimo (alertas de reposición)
UPDATE dbo.InventarioSucursal
SET    StockMinimo  = StockActual + 5 + ABS(CHECKSUM(NEWID())) % 10,
       PuntoReorden = StockActual + 10,
       StockMaximo  = (StockActual + 15) * 5
WHERE  ABS(CHECKSUM(NEWID())) % 100 < 6;

/* =====================================================================
   16. RESUMEN
   ===================================================================== */

SELECT N'Productos'        AS Tabla, COUNT(*) AS Registros FROM dbo.Productos
UNION ALL SELECT N'Clientes',         COUNT(*) FROM dbo.Clientes
UNION ALL SELECT N'Proveedores',      COUNT(*) FROM dbo.Proveedores
UNION ALL SELECT N'Compras',          COUNT(*) FROM dbo.Compras
UNION ALL SELECT N'Lotes',            COUNT(*) FROM dbo.Lotes
UNION ALL SELECT N'Inventario',       COUNT(*) FROM dbo.InventarioSucursal
UNION ALL SELECT N'Cajas',            COUNT(*) FROM dbo.Caja
UNION ALL SELECT N'Ventas',           COUNT(*) FROM dbo.Ventas
UNION ALL SELECT N'Detalle de ventas', COUNT(*) FROM dbo.DetalleVentas
UNION ALL SELECT N'Pagos',            COUNT(*) FROM dbo.Pagos
UNION ALL SELECT N'Gastos',           COUNT(*) FROM dbo.Gastos
UNION ALL SELECT N'Créditos pendientes', COUNT(*) FROM dbo.Ventas WHERE ACredito = 1 AND SaldoPendiente > 0
UNION ALL SELECT N'Lotes vencidos con stock', COUNT(*) FROM dbo.Lotes WHERE FechaVencimiento < @Hoy AND CantidadDisponible > 0;

SELECT s.Nombre AS Sucursal, u.Usuario AS Vendedor
FROM   #Suc x
JOIN   dbo.Sucursales s ON s.Id = x.IdSucursal
JOIN   dbo.Usuarios  u ON u.Id = x.IdUsuario;

COMMIT TRANSACTION;

PRINT N'Datos de prueba cargados correctamente.';
