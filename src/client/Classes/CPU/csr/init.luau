local csr = {}
function csr.new()
	return {
		mtvec = 0,
		mepc = 0,
		mcause = 0,
		mtval = 0,
		mstatus = 0,
	}
end
return csr
