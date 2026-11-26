namespace HerederosDelReyBackend.DTOs
{
    public class PostQueryFilter
    {
        private int _pageNumber = 1;
        private int _pageSize = 10;

        public int PageNumber
        {
            get => _pageNumber;
            set => _pageNumber = value < 1 ? 1 : value;
        }

        public int PageSize
        {
            get => _pageSize;
            set => _pageSize = value < 1 ? 10 : (value > 50 ? 50 : value);
        }

        public string? Buscar { get; set; }

        /// <summary>
        /// Sucursal para los listados que la tienen (ventas, compras, cajas,
        /// gastos, lotes). El controlador la fija según el token: un vendedor
        /// siempre ve solo la suya; el administrador elige (null = todas).
        /// </summary>
        public int? IdSucursal { get; set; }

        /// <summary>
        /// Inventario por sucursal: true = solo productos con stock mínimo
        /// definido (> 0) y stock actual igual o por debajo de ese mínimo
        /// (incluye los agotados).
        /// </summary>
        public bool SoloStockBajo { get; set; }

    }
}
