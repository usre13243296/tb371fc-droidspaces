import struct,sys,hashlib,os
p=sys.argv[1]
d=open(p,'rb').read()
print("size",len(d))
magic=d[:8]
print("magic",magic)
if magic==b'ANDROID!':
    (kern_size,kern_addr,ram_size,ram_addr,second_size,second_addr,tags_addr,page_size,
     hdr_version,os_version)=struct.unpack('<10I',d[8:48])
    print("kernel_size",kern_size,"kernel_addr",hex(kern_addr))
    print("ramdisk_size",ram_size,"ramdisk_addr",hex(ram_addr))
    print("second",second_size,"page_size",page_size,"header_version",hdr_version,"os_ver",hex(os_version))
    print("name",d[48:64].rstrip(b'\0'))
    print("cmdline",d[64:576].rstrip(b'\0'))
    print("id",d[576:608].hex())
    print("extra_cmdline",d[608:1632].rstrip(b'\0'))
    if hdr_version>=3:
        print("v3+ hdr_size",struct.unpack('<I',d[20:24])[0] if False else "")
    if hdr_version==4:
        sig_size=struct.unpack('<I',d[1580:1584])[0]
        print("v4 signature_size",sig_size)
